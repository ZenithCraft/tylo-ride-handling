import { Controller, Get, NotFoundException } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';

import { ReferralsService } from './referrals.service';
import {
  CurrentUser,
  type AuthenticatedUser,
} from '../auth/decorators/current-user.decorator';

@ApiTags('referrals')
@ApiBearerAuth()
@Controller({ path: 'referrals', version: '1' })
export class ReferralsController {
  constructor(private readonly referrals: ReferralsService) {}

  @Get('me')
  async me(@CurrentUser() user: AuthenticatedUser) {
    const summary = await this.referrals.summaryFor(user.accountId);
    if (!summary) throw new NotFoundException({ code: 'REFERRAL_NOT_FOUND' });
    return summary;
  }
}
