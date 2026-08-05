import { Controller, Get } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';

import { PrismaService } from '../../common/prisma/prisma.service';
import { Public } from '../auth/decorators/public.decorator';
import {
  COMPARISON,
  DRIVER_REQUIREMENTS,
  LEGAL,
  MEMBERSHIP_PLANS,
} from './app-content';

@ApiTags('app-config')
@Controller({ path: 'app-config', version: '1' })
export class AppConfigController {
  constructor(private readonly prisma: PrismaService) {}

  @Public()
  @Get()
  @ApiOperation({
    summary:
      'Content the app renders — membership plans, eligibility, launch progress. Served so copy and pricing change without a store release.',
  })
  async get() {
    const cities = await this.prisma.city.findMany({
      where: { active: true },
      orderBy: { name: 'asc' },
      include: { _count: { select: { preregistrations: true } } },
    });

    return {
      membershipPlans: MEMBERSHIP_PLANS,
      requirements: DRIVER_REQUIREMENTS,
      comparison: COMPARISON,
      legal: LEGAL,
      cities: cities.map((c) => ({
        id: c.id,
        name: c.name,
        state: c.state,
        launchDate: c.launchDate,
        // Registered drivers against the goal. Both are surfaced so the app
        // can render progress without a second call.
        driverGoal: c.driverGoal,
        driversRegistered: c._count.preregistrations,
      })),
    };
  }
}
