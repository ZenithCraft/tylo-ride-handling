import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as admin from 'firebase-admin';

import { PrismaService } from '../../common/prisma/prisma.service';
import type { AppConfig } from '../../config/configuration';

export interface PushMessage {
  title: string;
  body: string;
  /** deep link, e.g. `tylo://waitlist` */
  link?: string;
  data?: Record<string, string>;
}

export interface PushResult {
  sent: number;
  failed: number;
}

@Injectable()
export class PushService implements OnModuleInit {
  private readonly logger = new Logger(PushService.name);
  private app?: admin.app.App;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  onModuleInit(): void {
    if (this.config.get('PUSH_PROVIDER', { infer: true }) !== 'fcm') {
      this.logger.warn('PUSH_PROVIDER=console — notifications are logged, not sent');
      return;
    }

    const raw = this.config.get('FIREBASE_SERVICE_ACCOUNT_JSON', { infer: true });
    if (!raw) {
      throw new Error('FIREBASE_SERVICE_ACCOUNT_JSON is required for PUSH_PROVIDER=fcm');
    }

    this.app = admin.initializeApp({
      credential: admin.credential.cert(JSON.parse(raw) as admin.ServiceAccount),
    });
  }

  /**
   * Sends to every live device of the given accounts.
   *
   * Tokens FCM reports as unregistered are disabled rather than deleted, so a
   * reinstall can revive the row and the audit trail survives.
   */
  async sendToAccounts(accountIds: string[], message: PushMessage): Promise<PushResult> {
    if (accountIds.length === 0) return { sent: 0, failed: 0 };

    const devices = await this.prisma.deviceToken.findMany({
      where: { accountId: { in: accountIds }, disabledAt: null },
      select: { token: true },
    });
    if (devices.length === 0) return { sent: 0, failed: 0 };

    if (!this.app) {
      this.logger.warn(
        `[PUSH→${devices.length} devices] ${message.title} — ${message.body}`,
      );
      return { sent: devices.length, failed: 0 };
    }

    const tokens = devices.map((d) => d.token);
    let sent = 0;
    let failed = 0;
    const dead: string[] = [];

    // FCM caps multicast at 500 tokens per call.
    for (let i = 0; i < tokens.length; i += 500) {
      const batch = tokens.slice(i, i + 500);

      const res = await admin.messaging(this.app).sendEachForMulticast({
        tokens: batch,
        notification: { title: message.title, body: message.body },
        data: { ...(message.data ?? {}), ...(message.link ? { link: message.link } : {}) },
        android: { priority: 'high' },
        apns: { payload: { aps: { sound: 'default' } } },
      });

      sent += res.successCount;
      failed += res.failureCount;

      res.responses.forEach((r, idx) => {
        const code = r.error?.code;
        if (
          code === 'messaging/registration-token-not-registered' ||
          code === 'messaging/invalid-registration-token'
        ) {
          dead.push(batch[idx]);
        }
      });
    }

    if (dead.length) {
      await this.prisma.deviceToken.updateMany({
        where: { token: { in: dead } },
        data: { disabledAt: new Date() },
      });
      this.logger.log(`disabled ${dead.length} dead device tokens`);
    }

    return { sent, failed };
  }
}
