import { Injectable, Logger } from '@nestjs/common';
import { Prisma } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import { PushService } from '../notifications/push.service';
import type { CreateBroadcastDto } from './admin.dto';

@Injectable()
export class AdminBroadcastsService {
  private readonly logger = new Logger(AdminBroadcastsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly push: PushService,
  ) {}

  /** Audience size for the composer, before anything is sent. */
  async preview(dto: CreateBroadcastDto): Promise<{ recipientCount: number }> {
    const accountIds = await this.resolveAudience(dto);
    return { recipientCount: accountIds.length };
  }

  async send(dto: CreateBroadcastDto, adminId: string) {
    const accountIds = await this.resolveAudience(dto);

    // The row is written before sending so a crash mid-send still leaves a
    // record of what was attempted and to how many people.
    const broadcast = await this.prisma.broadcast.create({
      data: {
        adminUserId: adminId,
        title: dto.title,
        body: dto.body,
        segment: {
          cityIds: dto.cityIds ?? [],
          statuses: dto.statuses ?? [],
        },
        recipientCount: accountIds.length,
      },
    });

    const result = await this.push.sendToAccounts(accountIds, {
      title: dto.title,
      body: dto.body,
      link: 'tylo://waitlist',
      data: { broadcastId: broadcast.id },
    });

    return this.prisma.broadcast.update({
      where: { id: broadcast.id },
      data: { sentCount: result.sent, failedCount: result.failed, sentAt: new Date() },
    });
  }

  history(limit = 50) {
    return this.prisma.broadcast.findMany({
      orderBy: { createdAt: 'desc' },
      take: limit,
      include: { adminUser: { select: { name: true, email: true } } },
    });
  }

  private async resolveAudience(dto: CreateBroadcastDto): Promise<string[]> {
    const where: Prisma.PreregistrationWhereInput = {
      account: {
        deletedAt: null,
        // No live device token means no notification — excluding them keeps
        // the recipient count honest rather than flattering.
        devices: { some: { disabledAt: null } },
      },
    };

    if (dto.cityIds?.length) where.cityId = { in: dto.cityIds };
    if (dto.statuses?.length) where.status = { in: dto.statuses };

    const rows = await this.prisma.preregistration.findMany({
      where,
      select: { accountId: true },
    });

    return rows.map((r) => r.accountId);
  }
}
