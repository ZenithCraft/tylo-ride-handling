import { BadRequestException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import {
  DocumentStatus,
  DocumentType,
  OnboardingStep,
  PreregStatus,
  Prisma,
} from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import { ReferralsService } from '../referrals/referrals.service';
import { PersonalInfoDto, VehicleInfoDto } from './dto/preregistration.dto';
import {
  advanceSteps,
  ALL_DOCUMENTS,
  REQUIRED_DOCUMENTS,
  STEP_LABELS,
  STEP_ORDER,
  TOTAL_STEPS,
} from './onboarding';

/** Exactly the shape the mobile client's `PreregistrationState` expects. */
export interface PreregistrationStateDto {
  status: PreregStatus;
  nextStep: OnboardingStep | null;
  completedSteps: OnboardingStep[];
  /**
   * What the app prints beside the counter, and how many screens there are in
   * total. Served rather than compiled in so the flow can gain or lose a step
   * without every installed client disagreeing about "of 6".
   */
  flow: {
    steps: Array<{ step: OnboardingStep; label: string; position: number }>;
    totalSteps: number;
  };
  documents: Array<{
    type: DocumentType;
    status: DocumentStatus;
    /** False for inspection, which is collected but never gates submission. */
    required: boolean;
    rejectionReason?: string;
  }>;
  waitlist: {
    position: number;
    totalRegistered: number;
    city: string;
    launchDate: string | null;
    /** Drivers wanted before launch; null hides the progress figure. */
    driverGoal: number | null;
  } | null;
  referral: { code: string; invitedCount: number } | null;
}

@Injectable()
export class PreregistrationService {
  private readonly logger = new Logger(PreregistrationService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly referrals: ReferralsService,
  ) {}

  async getState(accountId: string): Promise<PreregistrationStateDto> {
    const prereg = await this.prisma.preregistration.findUnique({
      where: { accountId },
      include: { documents: true, city: true },
    });

    if (!prereg) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    const [referral, totalRegistered] = await Promise.all([
      this.referrals.summaryFor(accountId),
      prereg.waitlistNumber
        ? this.prisma.preregistration.count({ where: { waitlistNumber: { not: null } } })
        : Promise.resolve(0),
    ]);

    return {
      status: prereg.status,
      nextStep: prereg.nextStep,
      completedSteps: prereg.completedSteps,
      flow: {
        // Position is 1-based and offset by the intro screen, so the first
        // form is "Step 2 of 6" exactly as the design labels it.
        steps: STEP_ORDER.map((step, i) => ({
          step,
          label: STEP_LABELS[step] ?? step,
          position: i + 2,
        })),
        totalSteps: TOTAL_STEPS,
      },
      documents: ALL_DOCUMENTS.map((type) => {
        const d = prereg.documents.find((x) => x.type === type);
        return {
          type,
          status: d?.status ?? DocumentStatus.missing,
          // Inspection never blocks submission, and the app dims its row
          // rather than presenting it as an outstanding task.
          required: REQUIRED_DOCUMENTS.includes(type),
          ...(d?.rejectionReason ? { rejectionReason: d.rejectionReason } : {}),
        };
      }),
      waitlist: prereg.waitlistNumber
        ? {
            position: prereg.waitlistNumber,
            totalRegistered,
            city: prereg.city?.name ?? '—',
            launchDate: prereg.city?.launchDate?.toISOString() ?? null,
            driverGoal: prereg.city?.driverGoal ?? null,
          }
        : null,
      referral: referral
        ? { code: referral.code, invitedCount: referral.invitedCount }
        : null,
    };
  }

  async savePersonalInfo(
    accountId: string,
    dto: PersonalInfoDto,
  ): Promise<PreregistrationStateDto> {
    const prereg = await this.assertEditable(accountId);

    const city = await this.prisma.city.findFirst({
      where: { id: dto.cityId, active: true },
    });
    if (!city) {
      throw new BadRequestException({
        code: 'CITY_UNAVAILABLE',
        message: 'TYLO is not live in that city yet.',
      });
    }

    await this.prisma.preregistration.update({
      where: { accountId },
      data: {
        firstName: dto.firstName,
        lastName: dto.lastName,
        email: dto.email,
        phone: dto.phone,
        address: dto.address,
        cityId: dto.cityId,
        // The licence is its own step in the design, and it comes before the
        // vehicle: it proves the person, not the car.
        ...this.advance(prereg, OnboardingStep.personal_info, OnboardingStep.license),
      },
    });

    return this.getState(accountId);
  }

  async saveVehicle(
    accountId: string,
    dto: VehicleInfoDto,
  ): Promise<PreregistrationStateDto> {
    const prereg = await this.assertEditable(accountId);

    await this.prisma.$transaction([
      this.prisma.vehicle.upsert({
        where: { preregistrationId: prereg.id },
        create: { preregistrationId: prereg.id, ...dto },
        update: dto,
      }),
      this.prisma.preregistration.update({
        where: { id: prereg.id },
        data: this.advance(prereg, OnboardingStep.vehicle_info, OnboardingStep.documents),
      }),
    ]);

    return this.getState(accountId);
  }

  /**
   * Acknowledges the verification step.
   *
   * Phase 1 runs no background check and no identity verification — those are
   * Checkr and DIDIT, and they belong to the main app. The step exists so the
   * driver is told what happens at launch, which is why nothing here records a
   * consent: a consent captured months before the process it authorises is a
   * liability rather than a head start.
   */
  async acknowledgeVerification(accountId: string): Promise<PreregistrationStateDto> {
    const prereg = await this.assertEditable(accountId);

    await this.prisma.preregistration.update({
      where: { id: prereg.id },
      data: this.advance(
        prereg,
        OnboardingStep.verification,
        OnboardingStep.verification,
      ),
    });

    return this.getState(accountId);
  }

  async submit(accountId: string): Promise<PreregistrationStateDto> {
    const prereg = await this.prisma.preregistration.findUnique({
      where: { accountId },
      include: { documents: true, vehicle: true },
    });

    if (!prereg) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    // Idempotent: re-submitting an application already in review is a no-op,
    // so a double-tap or a retry cannot burn a second waitlist number.
    if (prereg.status !== PreregStatus.draft) return this.getState(accountId);

    const missing: string[] = [];
    if (!prereg.firstName || !prereg.lastName || !prereg.cityId) missing.push('personal_info');
    if (!prereg.vehicle) missing.push('vehicle_info');

    const uploaded = new Set(
      prereg.documents
        .filter((d) => d.status !== DocumentStatus.missing)
        .map((d) => d.type),
    );
    const missingDocs = REQUIRED_DOCUMENTS.filter((t) => !uploaded.has(t));
    if (missingDocs.length) missing.push(...missingDocs.map((d) => `document:${d}`));

    if (missing.length) {
      throw new BadRequestException({
        code: 'APPLICATION_INCOMPLETE',
        message: 'Some required information is still missing.',
        details: missing,
      });
    }

    // Positions come from a sequence, so concurrent submits cannot collide or
    // reuse a number. See prisma/migrations/…_waitlist_sequence.
    const [{ nextval }] = await this.prisma.$queryRaw<Array<{ nextval: bigint }>>`
      SELECT nextval('waitlist_number_seq')
    `;

    await this.prisma.preregistration.update({
      where: { id: prereg.id },
      data: {
        status: PreregStatus.submitted,
        nextStep: null,
        completedSteps: { set: STEP_ORDER },
        waitlistNumber: Number(nextval),
        submittedAt: new Date(),
      },
    });

    return this.getState(accountId);
  }

  private async assertEditable(accountId: string) {
    const prereg = await this.prisma.preregistration.findUnique({ where: { accountId } });
    if (!prereg) throw new NotFoundException({ code: 'PREREGISTRATION_NOT_FOUND' });

    if (
      prereg.status !== PreregStatus.draft &&
      prereg.status !== PreregStatus.documents_pending
    ) {
      throw new BadRequestException({
        code: 'APPLICATION_LOCKED',
        message: 'Your application is being reviewed and cannot be changed.',
      });
    }

    return prereg;
  }

  /**
   * Wraps the pure step logic in `onboarding.ts` as a Prisma update.
   *
   * Unchecked variant deliberately: `savePersonalInfo` writes the `cityId`
   * scalar alongside these fields, and Prisma will not mix a scalar foreign
   * key with the relation-style checked input.
   */
  private advance(
    current: { completedSteps: OnboardingStep[]; nextStep: OnboardingStep | null },
    completed: OnboardingStep,
    next: OnboardingStep,
  ): Prisma.PreregistrationUncheckedUpdateInput {
    const { completedSteps, nextStep } = advanceSteps(current, completed, next);
    return { completedSteps: { set: completedSteps }, nextStep };
  }
}
