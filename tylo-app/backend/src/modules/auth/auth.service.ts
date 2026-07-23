import {
  BadRequestException,
  Injectable,
  Logger,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { createHash, randomBytes } from 'node:crypto';
import { parsePhoneNumberFromString } from 'libphonenumber-js';
import { AccountStatus, OtpChannel, Prisma } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import { OtpService } from './otp.service';
import { ReferralsService } from '../referrals/referrals.service';
import type { AppConfig } from '../../config/configuration';

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

export interface SessionContext {
  userAgent?: string;
  ip?: string;
}

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly otp: OtpService,
    private readonly referrals: ReferralsService,
    private readonly jwt: JwtService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  /** Normalises to E.164 / lowercase so one identity cannot own two accounts. */
  normalise(channel: OtpChannel, destination: string): string {
    if (channel === OtpChannel.email) {
      const email = destination.trim().toLowerCase();
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
        throw new BadRequestException({
          code: 'INVALID_EMAIL',
          message: 'That email address is not valid.',
        });
      }
      return email;
    }

    const parsed = parsePhoneNumberFromString(destination, 'US');
    if (!parsed?.isValid()) {
      throw new BadRequestException({
        code: 'INVALID_PHONE',
        message: 'That phone number is not valid.',
      });
    }
    return parsed.number;
  }

  async requestOtp(
    channel: OtpChannel,
    destination: string,
    ip?: string,
  ): Promise<{ expiresAt: Date; destination: string }> {
    const normalised = this.normalise(channel, destination);
    const { expiresAt } = await this.otp.issue(channel, normalised, ip);
    return { expiresAt, destination: normalised };
  }

  async verifyOtp(
    channel: OtpChannel,
    destination: string,
    code: string,
    referralCode: string | undefined,
    ctx: SessionContext,
  ): Promise<TokenPair & { isNewAccount: boolean }> {
    const normalised = this.normalise(channel, destination);
    await this.otp.verify(normalised, code);

    const where =
      channel === OtpChannel.phone ? { phone: normalised } : { email: normalised };

    const existing = await this.prisma.account.findFirst({
      where: { ...where, deletedAt: null },
    });

    if (existing?.status === AccountStatus.suspended) {
      throw new UnauthorizedException({
        code: 'ACCOUNT_SUSPENDED',
        message: 'This account is suspended. Contact support.',
      });
    }

    let account = existing;
    const isNewAccount = !existing;

    if (!account) {
      // Account, draft application and referral code are created together —
      // a driver must never reach the app with a missing application row.
      account = await this.prisma.$transaction(async (tx) => {
        const created = await tx.account.create({
          data: {
            ...where,
            ...(channel === OtpChannel.phone
              ? { phoneVerifiedAt: new Date() }
              : { emailVerifiedAt: new Date() }),
            preregistration: {
              create: { ...where, status: 'draft', nextStep: 'personal_info' },
            },
          },
        });
        await this.referrals.createCodeFor(created.id, tx);
        return created;
      });

      if (referralCode) {
        // A bad referral code must never block a sign-up.
        await this.referrals
          .redeem(referralCode, account.id)
          .catch((e: Error) => this.logger.warn(`referral redemption failed: ${e.message}`));
      }
    } else {
      await this.prisma.account.update({
        where: { id: account.id },
        data:
          channel === OtpChannel.phone
            ? { phoneVerifiedAt: new Date() }
            : { emailVerifiedAt: new Date() },
      });
    }

    const tokens = await this.issueTokens(account.id, ctx);
    return { ...tokens, isNewAccount };
  }

  async issueTokens(accountId: string, ctx: SessionContext): Promise<TokenPair> {
    const accessTtl = this.config.get('JWT_ACCESS_TTL', { infer: true });
    const refreshDays = this.config.get('JWT_REFRESH_TTL_DAYS', { infer: true });

    const accessToken = await this.jwt.signAsync(
      { sub: accountId, typ: 'access' },
      {
        secret: this.config.get('JWT_ACCESS_SECRET', { infer: true }),
        expiresIn: accessTtl,
      },
    );

    // Opaque refresh token: revocable, and useless to anyone who reads the
    // database, since only its digest is stored.
    const refreshToken = randomBytes(48).toString('base64url');
    await this.prisma.session.create({
      data: {
        accountId,
        refreshTokenHash: this.hashToken(refreshToken),
        userAgent: ctx.userAgent,
        ip: ctx.ip,
        expiresAt: new Date(Date.now() + refreshDays * 86_400_000),
      },
    });

    return { accessToken, refreshToken, expiresIn: this.ttlSeconds(accessTtl) };
  }

  async refresh(refreshToken: string, ctx: SessionContext): Promise<TokenPair> {
    const session = await this.prisma.session.findUnique({
      where: { refreshTokenHash: this.hashToken(refreshToken) },
      include: { account: true },
    });

    if (
      !session ||
      session.revokedAt ||
      session.expiresAt < new Date() ||
      session.account.deletedAt ||
      session.account.status !== AccountStatus.active
    ) {
      throw new UnauthorizedException({
        code: 'INVALID_REFRESH_TOKEN',
        message: 'Session expired. Sign in again.',
      });
    }

    // Rotate: the presented token dies as its replacement is issued.
    await this.prisma.session.update({
      where: { id: session.id },
      data: { revokedAt: new Date() },
    });

    return this.issueTokens(session.accountId, ctx);
  }

  async logout(refreshToken: string): Promise<void> {
    await this.prisma.session.updateMany({
      where: { refreshTokenHash: this.hashToken(refreshToken), revokedAt: null },
      data: { revokedAt: new Date() },
    });
  }

  async revokeAllSessions(
    accountId: string,
    tx?: Prisma.TransactionClient,
  ): Promise<void> {
    await (tx ?? this.prisma).session.updateMany({
      where: { accountId, revokedAt: null },
      data: { revokedAt: new Date() },
    });
  }

  private hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }

  private ttlSeconds(ttl: string): number {
    const m = /^(\d+)([smhd])$/.exec(ttl);
    if (!m) return 900;
    return Number(m[1]) * { s: 1, m: 60, h: 3600, d: 86400 }[m[2] as 's' | 'm' | 'h' | 'd'];
  }
}
