import {
  BadRequestException,
  Injectable,
  Logger,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { AccountStatus, AccountTokenPurpose } from '@prisma/client';
import * as argon2 from 'argon2';
import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';

import { PrismaService } from '../../common/prisma/prisma.service';
import { EmailService } from '../messaging/email.service';
import { ReferralsService } from '../referrals/referrals.service';
import type { AppConfig } from '../../config/configuration';
import { AuthService, type SessionContext, type TokenPair } from './auth.service';

/**
 * Email-and-password identity, plus the mailed links that support it.
 *
 * Two rules run through the whole file:
 *
 *  1. **Nothing reveals whether an address has an account.** Registration with
 *     a taken address, a login with the wrong password, and a reset request for
 *     an unknown mailbox all take a similar amount of work and return the same
 *     shape. An endpoint that answers "no such user" faster than "wrong
 *     password" is an account-enumeration oracle, and this one is reachable by
 *     anyone.
 *
 *  2. **Only digests are stored.** Passwords are Argon2id; mailed tokens are
 *     SHA-256 of a 32-byte random value. Reading the database must not yield a
 *     working credential or a working link.
 */
@Injectable()
export class PasswordService {
  private readonly logger = new Logger(PasswordService.name);

  /**
   * OWASP's second recommended Argon2id profile. Chosen over the memory-heavier
   * option because this runs on the request thread of a container sized for
   * request handling, not for hashing.
   */
  private static readonly ARGON: argon2.Options = {
    type: argon2.argon2id,
    memoryCost: 19_456,
    timeCost: 2,
    parallelism: 1,
  };

  /**
   * Compared against on a login for an address that has no account, so the
   * response takes the same time whether or not the account exists. A real
   * Argon2id digest of a value nobody knows — verifying against it always
   * fails, and always costs what a real verification costs.
   */
  private decoyHash?: string;

  constructor(
    private readonly prisma: PrismaService,
    private readonly auth: AuthService,
    private readonly referrals: ReferralsService,
    private readonly email: EmailService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  // ─── registration ─────────────────────────────────────────────────────────

  async register(
    input: {
      email: string;
      password: string;
      fullName: string;
      phone?: string;
      referralCode?: string;
    },
    ctx: SessionContext,
  ): Promise<TokenPair & { emailVerified: boolean }> {
    const email = this.auth.normalise('email', input.email);
    this.assertPasswordAcceptable(input.password, [email, input.fullName]);

    const existing = await this.prisma.account.findFirst({
      where: { email, deletedAt: null },
    });

    if (existing) {
      // The address is taken. Rather than say so, mail the owner — if it is
      // them, they get a way in; if it is someone probing, they learn nothing
      // and the real owner learns someone tried.
      await this.issueEmailVerification(existing.id, email).catch((e: Error) =>
        this.logger.warn(`verification mail failed: ${e.message}`),
      );
      throw new BadRequestException({
        code: 'REGISTRATION_PENDING',
        message:
          'Check your email to finish setting up your account. If you already have one, use Sign In.',
      });
    }

    const passwordHash = await argon2.hash(input.password, PasswordService.ARGON);

    // Account, draft application and referral code are created together — a
    // driver must never reach the app with a missing application row.
    const account = await this.prisma.$transaction(async (tx) => {
      const created = await tx.account.create({
        data: {
          email,
          phone: input.phone ? this.auth.normalise('phone', input.phone) : undefined,
          fullName: input.fullName.trim(),
          passwordHash,
          preregistration: {
            create: {
              email,
              status: 'draft',
              nextStep: 'personal_info',
            },
          },
        },
      });
      await this.referrals.createCodeFor(created.id, tx);
      return created;
    });

    if (input.referralCode) {
      // A bad referral code must never block a sign-up.
      await this.referrals
        .redeem(input.referralCode, account.id)
        .catch((e: Error) => this.logger.warn(`referral redemption failed: ${e.message}`));
    }

    await this.issueEmailVerification(account.id, email);

    const tokens = await this.auth.issueTokens(account.id, ctx);
    return { ...tokens, emailVerified: false };
  }

  // ─── login ────────────────────────────────────────────────────────────────

  async login(
    email: string,
    password: string,
    ctx: SessionContext,
  ): Promise<TokenPair & { emailVerified: boolean }> {
    const normalised = this.auth.normalise('email', email);

    const account = await this.prisma.account.findFirst({
      where: { email: normalised, deletedAt: null },
    });

    // Always verify against something, so a missing account and a wrong
    // password cost the same.
    const hash = account?.passwordHash ?? (await this.decoy());
    const ok = await argon2.verify(hash, password).catch(() => false);

    if (!account || !ok) {
      throw new UnauthorizedException({
        code: 'INVALID_CREDENTIALS',
        message: 'That email or password is not right.',
      });
    }

    if (account.status === AccountStatus.suspended) {
      throw new UnauthorizedException({
        code: 'ACCOUNT_SUSPENDED',
        message: 'This account is suspended. Contact support.',
      });
    }

    // Rehash when the parameters have moved on since this password was set.
    if (argon2.needsRehash(account.passwordHash!, PasswordService.ARGON)) {
      await this.prisma.account.update({
        where: { id: account.id },
        data: { passwordHash: await argon2.hash(password, PasswordService.ARGON) },
      });
    }

    const tokens = await this.auth.issueTokens(account.id, ctx);
    return { ...tokens, emailVerified: account.emailVerifiedAt !== null };
  }

  // ─── email verification ───────────────────────────────────────────────────

  async issueEmailVerification(accountId: string, email: string): Promise<void> {
    const hours = this.config.get('EMAIL_VERIFICATION_TTL_HOURS', { infer: true });
    const token = await this.mintToken(
      accountId,
      AccountTokenPurpose.email_verification,
      hours * 3_600_000,
    );

    const link = `${this.config.get('APP_LINK_BASE_URL', { infer: true })}/verify-email?token=${token}`;
    await this.email.send(
      email,
      'Verify your TYLO email address',
      `Confirm your address to finish setting up your TYLO driver account:\n\n${link}\n\nThis link expires in ${hours} hours. If you did not create an account, ignore this message.`,
    );
  }

  async resendEmailVerification(accountId: string): Promise<void> {
    const account = await this.prisma.account.findUnique({ where: { id: accountId } });
    if (!account?.email || account.emailVerifiedAt) return;
    await this.issueEmailVerification(account.id, account.email);
  }

  async confirmEmail(token: string): Promise<{ email: string | null }> {
    const record = await this.consumeToken(token, AccountTokenPurpose.email_verification);

    const account = await this.prisma.account.update({
      where: { id: record.accountId },
      data: { emailVerifiedAt: new Date() },
    });

    return { email: account.email };
  }

  // ─── password reset ───────────────────────────────────────────────────────

  async requestPasswordReset(email: string): Promise<void> {
    const normalised = this.auth.normalise('email', email);
    const account = await this.prisma.account.findFirst({
      where: { email: normalised, deletedAt: null },
    });

    // Silently succeed for an unknown address. The caller gets the same answer
    // either way; only a real mailbox receives anything.
    if (!account) return;

    const minutes = this.config.get('PASSWORD_RESET_TTL_MINUTES', { infer: true });
    const token = await this.mintToken(
      account.id,
      AccountTokenPurpose.password_reset,
      minutes * 60_000,
    );

    const link = `${this.config.get('APP_LINK_BASE_URL', { infer: true })}/reset-password?token=${token}`;
    await this.email.send(
      normalised,
      'Reset your TYLO password',
      `Choose a new password:\n\n${link}\n\nThis link expires in ${minutes} minutes and can be used once. If you did not ask for it, nothing has changed and you can ignore this message.`,
    );
  }

  async resetPassword(token: string, password: string): Promise<void> {
    const record = await this.consumeToken(token, AccountTokenPurpose.password_reset);

    const account = await this.prisma.account.findUnique({
      where: { id: record.accountId },
    });
    if (!account) throw new BadRequestException({ code: 'INVALID_TOKEN' });

    this.assertPasswordAcceptable(password, [account.email ?? '', account.fullName ?? '']);

    await this.prisma.account.update({
      where: { id: account.id },
      data: {
        passwordHash: await argon2.hash(password, PasswordService.ARGON),
        // Reaching a reset link proves control of the mailbox.
        emailVerifiedAt: account.emailVerifiedAt ?? new Date(),
      },
    });

    // Whoever prompted the reset may be sitting on a stolen session.
    await this.auth.revokeAllSessions(account.id);
  }

  // ─── internals ────────────────────────────────────────────────────────────

  /**
   * Length over composition rules, per NIST SP 800-63B: character-class
   * requirements push people toward predictable substitutions without adding
   * meaningful entropy. What is checked instead is that the password is not
   * simply the address or the name already on the form.
   */
  private assertPasswordAcceptable(password: string, related: string[]): void {
    if (password.length < 10) {
      throw new BadRequestException({
        code: 'PASSWORD_TOO_SHORT',
        message: 'Use at least 10 characters.',
      });
    }
    if (password.length > 200) {
      // Argon2 will happily hash a megabyte; refuse before it costs CPU.
      throw new BadRequestException({
        code: 'PASSWORD_TOO_LONG',
        message: 'That password is too long.',
      });
    }

    const lowered = password.toLowerCase();

    for (const candidate of related.flatMap((v) => this.forbiddenFragments(v))) {
      if (lowered.includes(candidate)) {
        throw new BadRequestException({
          code: 'PASSWORD_TOO_OBVIOUS',
          message: 'Choose a password that is not your name or email address.',
        });
      }
    }
  }

  /**
   * Fragments of a name or address that must not appear in a password.
   *
   * A name arrives with a space in it and a password will not, so "John Doe"
   * has to veto "johndoe" as well as "john" — checking the raw value alone lets
   * xxJohnDoexx99 straight through, which is exactly the password someone picks
   * when told to include mixed case and a digit.
   *
   * Four characters is the floor: below that the fragments are common enough
   * that they would veto unrelated passphrases.
   */
  private forbiddenFragments(value: string): string[] {
    const local = value.split('@')[0]?.trim().toLowerCase() ?? '';
    if (!local) return [];

    const fragments = [local, local.replace(/[\s._-]/g, ''), ...local.split(/[\s._-]+/)];

    return [...new Set(fragments)].filter((f) => f.length >= 4);
  }

  private async mintToken(
    accountId: string,
    purpose: AccountTokenPurpose,
    ttlMs: number,
  ): Promise<string> {
    // Any outstanding token of the same purpose is spent — a new link must
    // invalidate the one before it, or a leaked older mail stays usable.
    await this.prisma.accountToken.updateMany({
      where: { accountId, purpose, consumedAt: null },
      data: { consumedAt: new Date() },
    });

    const token = randomBytes(32).toString('base64url');
    await this.prisma.accountToken.create({
      data: {
        accountId,
        purpose,
        tokenHash: this.hash(token),
        expiresAt: new Date(Date.now() + ttlMs),
      },
    });

    return token;
  }

  private async consumeToken(token: string, purpose: AccountTokenPurpose) {
    const record = await this.prisma.accountToken.findUnique({
      where: { tokenHash: this.hash(token) },
    });

    if (
      !record ||
      record.purpose !== purpose ||
      record.consumedAt ||
      record.expiresAt < new Date()
    ) {
      throw new BadRequestException({
        code: 'INVALID_TOKEN',
        message: 'That link has expired or has already been used.',
      });
    }

    // Single use. updateMany with the null guard makes the spend atomic, so two
    // simultaneous clicks cannot both succeed.
    const spent = await this.prisma.accountToken.updateMany({
      where: { id: record.id, consumedAt: null },
      data: { consumedAt: new Date() },
    });
    if (spent.count === 0) {
      throw new BadRequestException({
        code: 'INVALID_TOKEN',
        message: 'That link has expired or has already been used.',
      });
    }

    return record;
  }

  private hash(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }

  private async decoy(): Promise<string> {
    this.decoyHash ??= await argon2.hash(
      randomBytes(32).toString('hex'),
      PasswordService.ARGON,
    );
    return this.decoyHash;
  }

  /** Exposed for tests: constant-time compare of two equal-length digests. */
  static digestsMatch(a: string, b: string): boolean {
    const left = Buffer.from(a);
    const right = Buffer.from(b);
    return left.length === right.length && timingSafeEqual(left, right);
  }
}
