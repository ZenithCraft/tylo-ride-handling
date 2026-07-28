import { Injectable, Logger } from '@nestjs/common';
import { Cron, CronExpression } from '@nestjs/schedule';
import { DocumentStatus } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import { AccountService } from '../account/account.service';
import { PushService } from '../notifications/push.service';

/**
 * Scheduled housekeeping.
 *
 * Every job here is idempotent and bounded, so a missed run self-heals on the
 * next tick and a backlog cannot produce an unbounded query. Jobs run on all
 * replicas today — with more than one task, move these behind a lock or a
 * scheduled task definition.
 */
@Injectable()
export class MaintenanceService {
  private readonly logger = new Logger(MaintenanceService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly accounts: AccountService,
    private readonly push: PushService,
  ) {}

  /** Hard-deletes accounts past their grace window (App Store 5.1.1(v)). */
  @Cron(CronExpression.EVERY_DAY_AT_3AM)
  async purgeAccounts(): Promise<void> {
    const purged = await this.accounts.purgeExpiredAccounts();
    if (purged) this.logger.log(`purged ${purged} accounts`);
  }

  /**
   * Consumed and expired OTP challenges have no value after the fact and hold
   * a phone number, so they are deleted rather than archived.
   */
  @Cron(CronExpression.EVERY_HOUR)
  async pruneOtpChallenges(): Promise<void> {
    const { count } = await this.prisma.otpChallenge.deleteMany({
      where: { expiresAt: { lt: new Date(Date.now() - 86_400_000) } },
    });
    if (count) this.logger.log(`pruned ${count} OTP challenges`);
  }

  /**
   * Warns drivers whose licence or insurance expires within 30 days.
   *
   * Phase 1 only stores documents, but an expired licence at launch means a
   * driver who cannot be activated — cheaper to chase now than during onboarding.
   */
  @Cron(CronExpression.EVERY_DAY_AT_9AM)
  async warnExpiringDocuments(): Promise<void> {
    const horizon = new Date(Date.now() + 30 * 86_400_000);

    const expiring = await this.prisma.document.findMany({
      where: {
        status: { in: [DocumentStatus.uploaded, DocumentStatus.approved] },
        expiresAt: { not: null, lte: horizon, gte: new Date() },
      },
      include: { preregistration: { select: { accountId: true } } },
      take: 500,
    });

    if (expiring.length === 0) return;

    // One notification per driver even when several documents expire together.
    const byAccount = new Map<string, string[]>();
    for (const d of expiring) {
      const list = byAccount.get(d.preregistration.accountId) ?? [];
      list.push(d.type);
      byAccount.set(d.preregistration.accountId, list);
    }

    for (const [accountId, types] of byAccount) {
      await this.push.sendToAccounts([accountId], {
        title: 'A TYLO document is expiring',
        body: `Your ${types.join(' and ')} expires soon. Upload a new copy to stay ready for launch.`,
        link: 'tylo://documents',
      });
    }

    this.logger.log(`notified ${byAccount.size} drivers about expiring documents`);
  }
}
