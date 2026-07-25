import { BadRequestException, Injectable, Logger } from '@nestjs/common';
import { customAlphabet } from 'nanoid';
import { Prisma } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';

/** No 0/O/1/I/L — these codes get read aloud and typed by hand. */
const ALPHABET = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const newCode = customAlphabet(ALPHABET, 8);

export interface ReferralSummary {
  code: string;
  invitedCount: number;
  shareUrl: string;
}

@Injectable()
export class ReferralsService {
  private readonly logger = new Logger(ReferralsService.name);

  constructor(private readonly prisma: PrismaService) {}

  async createCodeFor(accountId: string, tx?: Prisma.TransactionClient): Promise<string> {
    const client = tx ?? this.prisma;

    // Collisions are vanishingly rare at 31^8, but a retry is cheaper than a
    // failed sign-up.
    for (let attempt = 0; attempt < 5; attempt++) {
      const code = newCode();
      try {
        await client.referralCode.create({ data: { accountId, code } });
        return code;
      } catch (e) {
        if (
          e instanceof Prisma.PrismaClientKnownRequestError &&
          e.code === 'P2002' &&
          attempt < 4
        ) {
          continue;
        }
        throw e;
      }
    }

    throw new Error('could not allocate a referral code');
  }

  async redeem(code: string, inviteeAccountId: string): Promise<void> {
    const referral = await this.prisma.referralCode.findUnique({
      where: { code: code.trim().toUpperCase() },
    });

    if (!referral) {
      throw new BadRequestException({
        code: 'REFERRAL_NOT_FOUND',
        message: 'That referral code is not valid.',
      });
    }

    if (referral.accountId === inviteeAccountId) {
      throw new BadRequestException({
        code: 'REFERRAL_SELF',
        message: 'You cannot use your own referral code.',
      });
    }

    // `inviteeAccountId` is unique, so a repeat redemption is a no-op rather
    // than a duplicate credit — the simplest defence against referral farming.
    await this.prisma.referralRedemption.upsert({
      where: { inviteeAccountId },
      create: {
        referralCodeId: referral.id,
        inviterAccountId: referral.accountId,
        inviteeAccountId,
      },
      update: {},
    });
  }

  async summaryFor(accountId: string): Promise<ReferralSummary | null> {
    const referral = await this.prisma.referralCode.findUnique({
      where: { accountId },
      include: { _count: { select: { redemptions: true } } },
    });

    if (!referral) return null;

    return {
      code: referral.code,
      invitedCount: referral._count.redemptions,
      shareUrl: `https://links.tylo.app/r/${referral.code}`,
    };
  }
}
