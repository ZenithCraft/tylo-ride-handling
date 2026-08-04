import {
  BadRequestException,
  HttpException,
  HttpStatus,
  Injectable,
  Logger,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createHash, randomInt, timingSafeEqual } from 'node:crypto';
import { OtpChannel } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import { SmsService } from '../messaging/sms.service';
import { EmailService } from '../messaging/email.service';
import type { AppConfig } from '../../config/configuration';

/**
 * One-time passcodes.
 *
 * Codes are stored as SHA-256 digests, never plaintext — a database dump must
 * not hand out live login codes. Verification is constant-time, attempts are
 * capped per challenge, and issuance is capped per destination.
 */
@Injectable()
export class OtpService {
  private readonly logger = new Logger(OtpService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly sms: SmsService,
    private readonly email: EmailService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  async issue(
    channel: OtpChannel,
    destination: string,
    ip?: string,
  ): Promise<{ expiresAt: Date }> {
    const ttl = this.config.get('OTP_TTL_SECONDS', { infer: true });
    const length = this.config.get('OTP_LENGTH', { infer: true });

    // Per-destination cap, independent of the IP-based throttler: one phone
    // number cannot be used to burn SMS credit from many addresses.
    const recent = await this.prisma.otpChallenge.count({
      where: { destination, createdAt: { gte: new Date(Date.now() - 3_600_000) } },
    });
    if (recent >= 5) {
      throw new HttpException(
        { code: 'OTP_RATE_LIMITED', message: 'Too many codes requested. Try again later.' },
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    // Invalidate outstanding challenges so only the newest code works.
    await this.prisma.otpChallenge.updateMany({
      where: { destination, consumedAt: null },
      data: { consumedAt: new Date() },
    });

    const code = this.generateCode(length);
    const expiresAt = new Date(Date.now() + ttl * 1000);

    await this.prisma.otpChallenge.create({
      data: { channel, destination, codeHash: this.hash(code), expiresAt, ip },
    });

    const body = `${code} is your TYLO verification code. It expires in ${Math.round(
      ttl / 60,
    )} minutes.`;

    // One consistent line for both channels, whichever provider is wired up,
    // so development never has to hunt through provider-specific formatting
    // for a code. Never in production: an OTP is a credential, and logging it
    // would put live codes into CloudWatch.
    if (!this.config.get('isProduction', { infer: true })) {
      this.logger.warn(
        `[OTP] ${channel} ${destination} → ${code} (expires ${expiresAt.toISOString()})`,
      );
    }

    if (channel === OtpChannel.phone) {
      await this.sms.send(destination, body);
    } else {
      await this.email.send(destination, 'Your TYLO verification code', body);
    }

    return { expiresAt };
  }

  async verify(destination: string, code: string): Promise<void> {
    const maxAttempts = this.config.get('OTP_MAX_ATTEMPTS', { infer: true });

    const challenge = await this.prisma.otpChallenge.findFirst({
      where: { destination, consumedAt: null },
      orderBy: { createdAt: 'desc' },
    });

    if (!challenge) {
      throw new BadRequestException({
        code: 'OTP_NOT_FOUND',
        message: 'Request a new code.',
      });
    }

    if (challenge.expiresAt < new Date()) {
      throw new BadRequestException({
        code: 'OTP_EXPIRED',
        message: 'That code has expired. Request a new one.',
      });
    }

    if (challenge.attempts >= maxAttempts) {
      await this.consume(challenge.id);
      throw new HttpException(
        { code: 'OTP_ATTEMPTS_EXCEEDED', message: 'Too many attempts. Request a new code.' },
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    if (!this.matches(code, challenge.codeHash)) {
      await this.prisma.otpChallenge.update({
        where: { id: challenge.id },
        data: { attempts: { increment: 1 } },
      });
      throw new BadRequestException({
        code: 'OTP_INVALID',
        message: 'That code is not correct.',
      });
    }

    await this.consume(challenge.id);
  }

  private consume(id: string) {
    return this.prisma.otpChallenge.update({
      where: { id },
      data: { consumedAt: new Date() },
    });
  }

  private generateCode(length: number): string {
    let out = '';
    for (let i = 0; i < length; i++) out += randomInt(0, 10).toString();
    return out;
  }

  private hash(code: string): string {
    return createHash('sha256').update(code).digest('hex');
  }

  private matches(code: string, expectedHash: string): boolean {
    const a = Buffer.from(this.hash(code), 'hex');
    const b = Buffer.from(expectedHash, 'hex');
    return a.length === b.length && timingSafeEqual(a, b);
  }
}
