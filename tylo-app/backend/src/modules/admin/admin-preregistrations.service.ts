import { Injectable, Logger, NotFoundException } from '@nestjs/common';
import { ActorType, DocumentStatus, DocumentType, PreregStatus, Prisma } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import { StorageService } from '../storage/storage.service';
import { PushService } from '../notifications/push.service';
import { csvRow } from './csv';
import type { ListPreregistrationsDto } from './admin.dto';

@Injectable()
export class AdminPreregistrationsService {
  private readonly logger = new Logger(AdminPreregistrationsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
    private readonly push: PushService,
  ) {}

  private buildWhere(q: ListPreregistrationsDto): Prisma.PreregistrationWhereInput {
    const where: Prisma.PreregistrationWhereInput = { account: { deletedAt: null } };

    if (q.status) where.status = q.status;
    if (q.cityId) where.cityId = q.cityId;

    if (q.search) {
      const term = q.search.trim();
      where.OR = [
        { firstName: { contains: term, mode: 'insensitive' } },
        { lastName: { contains: term, mode: 'insensitive' } },
        { email: { contains: term, mode: 'insensitive' } },
        { phone: { contains: term } },
      ];
      const asNumber = Number(term.replace(/^#/, ''));
      if (Number.isInteger(asNumber) && asNumber > 0) {
        where.OR.push({ waitlistNumber: asNumber });
      }
    }

    if (q.submittedFrom || q.submittedTo) {
      where.submittedAt = {
        ...(q.submittedFrom ? { gte: new Date(q.submittedFrom) } : {}),
        ...(q.submittedTo ? { lte: new Date(q.submittedTo) } : {}),
      };
    }

    return where;
  }

  async list(q: ListPreregistrationsDto) {
    const where = this.buildWhere(q);
    const take = Math.min(q.limit ?? 25, 100);
    const skip = ((q.page ?? 1) - 1) * take;

    const [rows, total] = await this.prisma.$transaction([
      this.prisma.preregistration.findMany({
        where,
        include: {
          city: { select: { name: true, state: true } },
          vehicle: { select: { make: true, model: true, year: true } },
          documents: { select: { type: true, status: true } },
        },
        orderBy: { [q.sortBy ?? 'createdAt']: q.sortDir ?? 'desc' },
        take,
        skip,
      }),
      this.prisma.preregistration.count({ where }),
    ]);

    return {
      data: rows.map((r) => ({
        id: r.id,
        waitlistNumber: r.waitlistNumber,
        name: [r.firstName, r.lastName].filter(Boolean).join(' ') || null,
        email: r.email,
        phone: r.phone,
        city: r.city ? `${r.city.name}, ${r.city.state}` : null,
        vehicle: r.vehicle ? `${r.vehicle.year} ${r.vehicle.make} ${r.vehicle.model}` : null,
        status: r.status,
        documentsComplete: r.documents.filter((d) => d.status !== DocumentStatus.missing)
          .length,
        submittedAt: r.submittedAt,
        createdAt: r.createdAt,
      })),
      meta: { total, page: q.page ?? 1, limit: take, pages: Math.ceil(total / take) },
    };
  }

  async detail(id: string) {
    const r = await this.prisma.preregistration.findUnique({
      where: { id },
      include: {
        account: { select: { id: true, phone: true, email: true, createdAt: true } },
        city: true,
        vehicle: true,
        documents: true,
      },
    });

    if (!r) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    // Presigned GETs are minted per request and expire in five minutes, so a
    // shared screenshot of this page does not leak a permanent document URL.
    const documents = await Promise.all(
      r.documents.map(async (d) => ({
        id: d.id,
        type: d.type,
        status: d.status,
        rejectionReason: d.rejectionReason,
        uploadedAt: d.uploadedAt,
        expiresAt: d.expiresAt,
        viewUrl: d.storageKey ? await this.storage.presignGet(d.storageKey, 300) : null,
      })),
    );

    return { ...r, documents };
  }

  async reviewDocument(
    id: string,
    type: DocumentType,
    decision: 'approve' | 'reject',
    adminId: string,
    reason?: string,
  ) {
    const prereg = await this.prisma.preregistration.findUnique({
      where: { id },
      select: { id: true, accountId: true },
    });
    if (!prereg) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    const approved = decision === 'approve';

    await this.prisma.document.update({
      where: { preregistrationId_type: { preregistrationId: id, type } },
      data: {
        status: approved ? DocumentStatus.approved : DocumentStatus.rejected,
        rejectionReason: approved ? null : (reason ?? 'Not legible'),
        reviewedAt: new Date(),
        reviewedBy: adminId,
      },
    });

    // A rejection hands the application back to the driver; the client routes
    // to DocumentsFix off this status.
    if (!approved) {
      await this.prisma.preregistration.update({
        where: { id },
        data: { status: PreregStatus.documents_pending },
      });

      await this.push.sendToAccounts([prereg.accountId], {
        title: 'Action needed on your TYLO application',
        body: `Your ${type} needs to be re-uploaded.`,
        link: 'tylo://documents',
      });
    }

    await this.audit(adminId, `document.${decision}`, 'Document', id, { type, reason });
    return this.detail(id);
  }

  async reviewApplication(
    id: string,
    decision: 'approve' | 'reject',
    adminId: string,
    reason?: string,
  ) {
    const prereg = await this.prisma.preregistration.findUnique({
      where: { id },
      select: { id: true, accountId: true },
    });
    if (!prereg) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    const approved = decision === 'approve';

    await this.prisma.preregistration.update({
      where: { id },
      data: {
        status: approved ? PreregStatus.approved : PreregStatus.rejected,
        reviewedAt: new Date(),
        reviewedBy: adminId,
        rejectionReason: approved ? null : reason,
      },
    });

    await this.push.sendToAccounts([prereg.accountId], {
      title: approved ? "You're on the TYLO list" : 'Update on your TYLO application',
      body: approved
        ? 'Your pre-registration is approved. We will notify you at launch.'
        : (reason ?? 'Please contact support for details.'),
      link: 'tylo://waitlist',
    });

    await this.audit(adminId, `application.${decision}`, 'Preregistration', id, { reason });
    return this.detail(id);
  }

  /**
   * Streams export rows. Cursor pagination rather than offset, so a 50k-row
   * export holds one batch in memory instead of the whole table.
   */
  async *exportRows(q: ListPreregistrationsDto): AsyncGenerator<string> {
    yield csvRow([
      'waitlist_number',
      'first_name',
      'last_name',
      'email',
      'phone',
      'city',
      'state',
      'vehicle_year',
      'vehicle_make',
      'vehicle_model',
      'plate',
      'status',
      'documents_uploaded',
      'referral_code',
      'referrals_made',
      'submitted_at',
      'created_at',
    ]);

    const where = this.buildWhere(q);
    const batch = 500;
    let cursor: string | undefined;

    for (;;) {
      const rows = await this.prisma.preregistration.findMany({
        where,
        include: {
          city: true,
          vehicle: true,
          documents: { select: { status: true } },
          account: {
            include: {
              referralCode: { include: { _count: { select: { redemptions: true } } } },
            },
          },
        },
        orderBy: { id: 'asc' },
        take: batch,
        ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      });

      if (rows.length === 0) return;

      for (const r of rows) {
        yield csvRow([
          r.waitlistNumber ?? '',
          r.firstName ?? '',
          r.lastName ?? '',
          r.email ?? '',
          r.phone ?? '',
          r.city?.name ?? '',
          r.city?.state ?? '',
          r.vehicle?.year ?? '',
          r.vehicle?.make ?? '',
          r.vehicle?.model ?? '',
          r.vehicle?.plate ?? '',
          r.status,
          r.documents.filter((d) => d.status !== DocumentStatus.missing).length,
          r.account.referralCode?.code ?? '',
          r.account.referralCode?._count.redemptions ?? 0,
          r.submittedAt?.toISOString() ?? '',
          r.createdAt.toISOString(),
        ]);
      }

      cursor = rows[rows.length - 1].id;
      if (rows.length < batch) return;
    }
  }

  private audit(
    adminId: string,
    action: string,
    entity: string,
    entityId: string,
    metadata: Record<string, unknown>,
  ) {
    return this.prisma.auditLog.create({
      data: {
        actorType: ActorType.admin,
        actorId: adminId,
        action,
        entity,
        entityId,
        metadata: metadata as Prisma.InputJsonValue,
      },
    });
  }
}
