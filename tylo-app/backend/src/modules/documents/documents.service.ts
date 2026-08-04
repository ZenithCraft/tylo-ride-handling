import { BadRequestException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { randomUUID } from 'node:crypto';
import {
  DocumentStatus,
  DocumentType,
  OnboardingStep,
  PreregStatus,
} from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import { StorageService } from '../storage/storage.service';
import { advanceSteps, REQUIRED_DOCUMENTS } from '../preregistration/onboarding';
import type { AppConfig } from '../../config/configuration';

const ALLOWED_MIME = ['image/jpeg', 'image/png', 'application/pdf'] as const;

@Injectable()
export class DocumentsService {
  private readonly logger = new Logger(DocumentsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  async createUploadUrl(
    accountId: string,
    type: DocumentType,
    mimeType: string,
    sizeBytes: number,
  ): Promise<{ documentId: string; uploadUrl: string; expiresAt: Date }> {
    if (!ALLOWED_MIME.includes(mimeType as (typeof ALLOWED_MIME)[number])) {
      throw new BadRequestException({
        code: 'UNSUPPORTED_MEDIA_TYPE',
        message: 'Upload a JPEG, PNG or PDF.',
      });
    }

    const max = this.config.get('UPLOAD_MAX_BYTES', { infer: true });
    if (sizeBytes <= 0 || sizeBytes > max) {
      throw new BadRequestException({
        code: 'FILE_TOO_LARGE',
        message: `Files must be under ${Math.floor(max / 1024 / 1024)}MB.`,
      });
    }

    const prereg = await this.prisma.preregistration.findUnique({
      where: { accountId },
      select: { id: true, status: true },
    });
    if (!prereg) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    if (
      prereg.status === PreregStatus.approved ||
      prereg.status === PreregStatus.under_review
    ) {
      throw new BadRequestException({
        code: 'DOCUMENTS_LOCKED',
        message: 'Your documents are being reviewed.',
      });
    }

    const documentId = randomUUID();
    const key = this.storage.buildKey(accountId, type, documentId, mimeType);
    const { url, expiresAt } = await this.storage.presignPut(key, mimeType, sizeBytes);

    // Stays `missing` until the client confirms the PUT succeeded — a
    // presigned URL that is never used must not look like a real document.
    await this.prisma.document.upsert({
      where: { preregistrationId_type: { preregistrationId: prereg.id, type } },
      create: {
        id: documentId,
        preregistrationId: prereg.id,
        type,
        status: DocumentStatus.missing,
        storageKey: key,
        mimeType,
        sizeBytes,
      },
      update: {
        storageKey: key,
        mimeType,
        sizeBytes,
        status: DocumentStatus.missing,
        rejectionReason: null,
      },
    });

    return { documentId, uploadUrl: url, expiresAt };
  }

  async confirmUpload(accountId: string, type: DocumentType): Promise<void> {
    const prereg = await this.prisma.preregistration.findUnique({
      where: { accountId },
      select: { id: true },
    });
    if (!prereg) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    const doc = await this.prisma.document.findUnique({
      where: { preregistrationId_type: { preregistrationId: prereg.id, type } },
    });

    if (!doc?.storageKey) {
      throw new BadRequestException({
        code: 'NO_UPLOAD_PENDING',
        message: 'Request an upload URL first.',
      });
    }

    await this.prisma.document.update({
      where: { id: doc.id },
      data: { status: DocumentStatus.uploaded, uploadedAt: new Date() },
    });

    await this.advanceWhenComplete(prereg.id);
  }

  /**
   * Moves the application on to `review` once every required document is
   * present.
   *
   * Uploading is the only step that does not advance the cursor by itself —
   * a driver provides three documents in any order, so completion is a
   * property of the set rather than of the last upload. Without this the
   * client's router computes a target of `documents` forever and bounces the
   * driver back the moment they try to continue, which makes the application
   * impossible to submit.
   */
  private async advanceWhenComplete(preregistrationId: string): Promise<void> {
    const prereg = await this.prisma.preregistration.findUnique({
      where: { id: preregistrationId },
      include: { documents: true },
    });

    // Only a draft advances. Re-uploading after a rejection must not rewind a
    // submitted application back into the onboarding stack.
    if (!prereg || prereg.status !== PreregStatus.draft) return;

    const provided = new Set(
      prereg.documents
        .filter((d) => d.status !== DocumentStatus.missing)
        .map((d) => d.type),
    );
    if (!REQUIRED_DOCUMENTS.every((t) => provided.has(t))) return;

    const { completedSteps, nextStep } = advanceSteps(
      prereg,
      OnboardingStep.documents,
      OnboardingStep.review,
    );

    await this.prisma.preregistration.update({
      where: { id: preregistrationId },
      data: { completedSteps: { set: completedSteps }, nextStep },
    });
  }

  async list(accountId: string) {
    const prereg = await this.prisma.preregistration.findUnique({
      where: { accountId },
      include: { documents: { orderBy: { type: 'asc' } } },
    });
    if (!prereg) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    return prereg.documents.map((d) => ({
      type: d.type,
      status: d.status,
      rejectionReason: d.rejectionReason,
      uploadedAt: d.uploadedAt,
    }));
  }
}
