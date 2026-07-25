import { Injectable, Logger, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { AccountStatus, ActorType } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import { StorageService } from '../storage/storage.service';
import { EmailService } from '../messaging/email.service';
import type { AppConfig } from '../../config/configuration';

/**
 * Account lifecycle, including deletion.
 *
 * In-app deletion is mandatory for App Store review (Guideline 5.1.1(v)) —
 * not optional polish. It is a two-phase soft delete: access ends
 * immediately, data is purged after a grace window that also covers a driver
 * who deleted by mistake.
 */
@Injectable()
export class AccountService {
  private readonly logger = new Logger(AccountService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: StorageService,
    private readonly email: EmailService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  async getProfile(accountId: string) {
    const account = await this.prisma.account.findFirst({
      where: { id: accountId, deletedAt: null },
      include: { preregistration: { include: { vehicle: true, city: true } } },
    });

    if (!account) throw new NotFoundException({ code: 'ACCOUNT_NOT_FOUND' });

    return {
      id: account.id,
      phone: account.phone,
      email: account.email,
      locale: account.locale,
      createdAt: account.createdAt,
      preregistration: account.preregistration && {
        firstName: account.preregistration.firstName,
        lastName: account.preregistration.lastName,
        status: account.preregistration.status,
        waitlistNumber: account.preregistration.waitlistNumber,
        city: account.preregistration.city?.name ?? null,
        vehicle: account.preregistration.vehicle,
      },
    };
  }

  async setLocale(accountId: string, locale: string): Promise<void> {
    await this.prisma.account.update({ where: { id: accountId }, data: { locale } });
  }

  async requestDeletion(accountId: string, ip?: string): Promise<{ purgeAt: Date }> {
    const graceDays = this.config.get('ACCOUNT_PURGE_DAYS', { infer: true });
    const now = new Date();
    const purgeAt = new Date(now.getTime() + graceDays * 86_400_000);

    const account = await this.prisma.account.findFirst({
      where: { id: accountId, deletedAt: null },
    });
    if (!account) throw new NotFoundException({ code: 'ACCOUNT_NOT_FOUND' });

    await this.prisma.$transaction([
      this.prisma.account.update({
        where: { id: accountId },
        data: { status: AccountStatus.deleted, deletedAt: now, purgeAt },
      }),
      // Access ends now, not at purge time.
      this.prisma.session.updateMany({
        where: { accountId, revokedAt: null },
        data: { revokedAt: now },
      }),
      this.prisma.deviceToken.updateMany({
        where: { accountId, disabledAt: null },
        data: { disabledAt: now },
      }),
      this.prisma.auditLog.create({
        data: {
          actorType: ActorType.account,
          actorId: accountId,
          action: 'account.deletion_requested',
          entity: 'Account',
          entityId: accountId,
          metadata: { purgeAt: purgeAt.toISOString() },
          ip,
        },
      }),
    ]);

    if (account.email) {
      await this.email
        .send(
          account.email,
          'Your TYLO account has been deleted',
          `Your account and pre-registration have been removed. Your data will be permanently erased on ${purgeAt.toDateString()}.`,
        )
        .catch((e: Error) => this.logger.warn(`deletion email failed: ${e.message}`));
    }

    return { purgeAt };
  }

  /**
   * Hard purge. Database cascades remove the application, vehicle, documents,
   * devices, sessions and referral rows; S3 objects are deleted explicitly
   * because the database knows nothing about them.
   */
  async purgeExpiredAccounts(): Promise<number> {
    const due = await this.prisma.account.findMany({
      where: { deletedAt: { not: null }, purgeAt: { lte: new Date() } },
      select: { id: true },
      take: 500,
    });

    let purged = 0;

    for (const { id } of due) {
      try {
        await this.storage.deletePrefix(`preregistrations/${id}/`);
        await this.prisma.account.delete({ where: { id } });
        await this.prisma.auditLog.create({
          data: {
            actorType: ActorType.system,
            action: 'account.purged',
            entity: 'Account',
            entityId: id,
          },
        });
        purged++;
      } catch (e) {
        // One bad account must not stall the queue.
        this.logger.error(`purge failed for ${id}: ${(e as Error).message}`);
      }
    }

    return purged;
  }
}
