import { Controller, Get, ServiceUnavailableException, VERSION_NEUTRAL } from '@nestjs/common';
import { ApiExcludeController } from '@nestjs/swagger';

import { PrismaService } from './prisma/prisma.service';
import { Public } from '../modules/auth/decorators/public.decorator';

/**
 * ALB/ECS probes. `/health` is a liveness check that must never touch a
 * dependency — a slow database should not cause the orchestrator to kill an
 * otherwise healthy container. `/health/ready` is the readiness check.
 */
@ApiExcludeController()
@Public()
@Controller({ path: 'health', version: VERSION_NEUTRAL })
export class HealthController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  live() {
    return { status: 'ok', uptime: Math.round(process.uptime()) };
  }

  @Get('ready')
  async ready() {
    try {
      await this.prisma.$queryRaw`SELECT 1`;
      return { status: 'ready' };
    } catch {
      throw new ServiceUnavailableException({
        code: 'NOT_READY',
        message: 'database unavailable',
      });
    }
  }
}
