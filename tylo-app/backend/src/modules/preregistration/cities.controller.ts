import { Controller, Get } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';

import { PrismaService } from '../../common/prisma/prisma.service';
import { Public } from '../auth/decorators/public.decorator';

@ApiTags('cities')
@Controller({ path: 'cities', version: '1' })
export class CitiesController {
  constructor(private readonly prisma: PrismaService) {}

  @Public()
  @Get()
  @ApiOperation({ summary: 'Cities open for pre-registration (city picker)' })
  list() {
    return this.prisma.city.findMany({
      where: { active: true },
      orderBy: { name: 'asc' },
      select: { id: true, name: true, state: true, slug: true },
    });
  }
}
