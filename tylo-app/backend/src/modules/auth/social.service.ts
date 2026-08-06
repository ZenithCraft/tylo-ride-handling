import { Injectable, Logger, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { AccountStatus } from '@prisma/client';
import { createRemoteJWKSet, jwtVerify, type JWTPayload } from 'jose';

import { PrismaService } from '../../common/prisma/prisma.service';
import { ReferralsService } from '../referrals/referrals.service';
import type { AppConfig } from '../../config/configuration';
import { AuthService, type SessionContext, type TokenPair } from './auth.service';

type Provider = 'apple' | 'google';

interface ProviderConfig {
  issuers: string[];
  jwksUrl: string;
}

const PROVIDERS: Record<Provider, ProviderConfig> = {
  apple: {
    issuers: ['https://appleid.apple.com'],
    jwksUrl: 'https://appleid.apple.com/auth/keys',
  },
  google: {
    // Google has issued both forms for years and still does; accepting only
    // one of them rejects perfectly valid tokens.
    issuers: ['https://accounts.google.com', 'accounts.google.com'],
    jwksUrl: 'https://www.googleapis.com/oauth2/v3/certs',
  },
};

/**
 * Sign in with Apple and Google.
 *
 * The client hands over the provider's `id_token` and nothing else. It is
 * verified here against the provider's published keys — signature, issuer,
 * audience and expiry — because a decoded claim from the client is just a
 * string the client chose. That check is the entire security of this flow.
 *
 * Apple's rule cuts both ways: offering Google sign-in obliges the app to offer
 * Sign in with Apple as well, which is why both land together rather than
 * whichever is easier first.
 */
@Injectable()
export class SocialService {
  private readonly logger = new Logger(SocialService.name);

  /** Key sets are cached and rotated by `jose`; building one per request would
   * fetch Apple's keys on every sign-in. */
  private readonly jwks = new Map<Provider, ReturnType<typeof createRemoteJWKSet>>();

  constructor(
    private readonly prisma: PrismaService,
    private readonly auth: AuthService,
    private readonly referrals: ReferralsService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  async signIn(
    provider: Provider,
    input: { idToken: string; fullName?: string; referralCode?: string },
    ctx: SessionContext,
  ): Promise<TokenPair & { emailVerified: boolean; isNewAccount: boolean }> {
    const claims = await this.verify(provider, input.idToken);

    const subject = claims.sub;
    if (!subject) {
      throw new UnauthorizedException({
        code: 'INVALID_IDENTITY_TOKEN',
        message: 'Could not sign you in with that account.',
      });
    }

    // Apple only asserts an email on the first authorisation, and relay
    // addresses change if the user turns off forwarding. The subject is the
    // stable identifier; email is a convenience.
    const email =
      typeof claims.email === 'string' ? claims.email.trim().toLowerCase() : null;
    // Apple sends this as the string "true" in some token versions.
    const emailVerifiedClaim =
      claims.email_verified === true || claims.email_verified === 'true';

    const subjectField = provider === 'apple' ? 'appleSub' : 'googleSub';

    let account = await this.prisma.account.findFirst({
      where: { [subjectField]: subject, deletedAt: null },
    });

    // No account for this provider subject. If the verified email already has
    // one, link them rather than creating a second identity for one person —
    // but only when the provider vouched for the address.
    if (!account && email && emailVerifiedClaim) {
      const byEmail = await this.prisma.account.findFirst({
        where: { email, deletedAt: null },
      });
      if (byEmail) {
        account = await this.prisma.account.update({
          where: { id: byEmail.id },
          data: {
            [subjectField]: subject,
            emailVerifiedAt: byEmail.emailVerifiedAt ?? new Date(),
          },
        });
      }
    }

    const isNewAccount = !account;

    if (!account) {
      account = await this.prisma.$transaction(async (tx) => {
        const created = await tx.account.create({
          data: {
            email,
            emailVerifiedAt: email && emailVerifiedClaim ? new Date() : null,
            fullName: input.fullName?.trim() ?? this.nameFrom(claims),
            [subjectField]: subject,
            preregistration: {
              create: { email, status: 'draft', nextStep: 'personal_info' },
            },
          },
        });
        await this.referrals.createCodeFor(created.id, tx);
        return created;
      });

      if (input.referralCode) {
        await this.referrals
          .redeem(input.referralCode, account.id)
          .catch((e: Error) =>
            this.logger.warn(`referral redemption failed: ${e.message}`),
          );
      }
    }

    if (account.status === AccountStatus.suspended) {
      throw new UnauthorizedException({
        code: 'ACCOUNT_SUSPENDED',
        message: 'This account is suspended. Contact support.',
      });
    }

    const tokens = await this.auth.issueTokens(account.id, ctx);
    return {
      ...tokens,
      emailVerified: account.emailVerifiedAt !== null,
      isNewAccount,
    };
  }

  private async verify(provider: Provider, idToken: string): Promise<JWTPayload> {
    const audiences = this.audiences(provider);
    if (audiences.length === 0) {
      // Refuse rather than skip the audience check. A token minted for someone
      // else's app is signed by the same provider and would otherwise verify.
      this.logger.error(`${provider} sign-in attempted with no client ids configured`);
      throw new UnauthorizedException({
        code: 'PROVIDER_NOT_CONFIGURED',
        message: 'That sign-in method is not available yet.',
      });
    }

    const { issuers, jwksUrl } = PROVIDERS[provider];

    let keys = this.jwks.get(provider);
    if (!keys) {
      keys = createRemoteJWKSet(new URL(jwksUrl));
      this.jwks.set(provider, keys);
    }

    try {
      const { payload } = await jwtVerify(idToken, keys, {
        issuer: issuers,
        audience: audiences,
        // The provider's own expiry is authoritative; allow a little skew for
        // a device with a wandering clock.
        clockTolerance: 60,
      });
      return payload;
    } catch (e) {
      this.logger.warn(`${provider} token rejected: ${(e as Error).message}`);
      throw new UnauthorizedException({
        code: 'INVALID_IDENTITY_TOKEN',
        message: 'Could not sign you in with that account.',
      });
    }
  }

  private audiences(provider: Provider): string[] {
    const raw = this.config.get(
      provider === 'apple' ? 'APPLE_CLIENT_IDS' : 'GOOGLE_CLIENT_IDS',
      { infer: true },
    );
    return raw
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
  }

  /** Google puts a display name on the token; Apple never does. */
  private nameFrom(claims: JWTPayload): string | undefined {
    const name = claims.name;
    return typeof name === 'string' && name.trim() ? name.trim() : undefined;
  }
}
