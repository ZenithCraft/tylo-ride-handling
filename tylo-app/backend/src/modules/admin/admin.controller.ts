import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseIntPipe,
  ParseUUIDPipe,
  Post,
  Query,
  Res,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AdminRole } from '@prisma/client';
import type { Response } from 'express';

import { Public } from '../auth/decorators/public.decorator';
import { AdminPreregistrationsService } from './admin-preregistrations.service';
import { AdminAnalyticsService } from './admin-analytics.service';
import { AdminBroadcastsService } from './admin-broadcasts.service';
import {
  AdminGuard,
  CurrentAdmin,
  Roles,
  RolesGuard,
  type AuthenticatedAdmin,
} from './admin.decorators';
import {
  CreateBroadcastDto,
  ListPreregistrationsDto,
  ReviewApplicationDto,
  ReviewDocumentDto,
} from './admin.dto';

/**
 * Every route here is admin-authenticated.
 *
 * `@Public()` opts the class out of the *driver* JWT guard that runs globally;
 * `AdminGuard` then requires an admin token. Both sit at class level so a new
 * route cannot ship unguarded by someone forgetting a decorator.
 */
@ApiTags('admin')
@ApiBearerAuth()
@Public()
@UseGuards(AdminGuard, RolesGuard)
@Controller({ path: 'admin', version: '1' })
export class AdminController {
  constructor(
    private readonly preregs: AdminPreregistrationsService,
    private readonly analytics: AdminAnalyticsService,
    private readonly broadcasts: AdminBroadcastsService,
  ) {}

  // ── pre-registrations ─────────────────────────────────────────────────────

  @Get('preregistrations')
  list(@Query() query: ListPreregistrationsDto) {
    return this.preregs.list(query);
  }

  // Declared before ':id' so "export" is not parsed as a UUID.
  @Get('preregistrations/export')
  @ApiOperation({ summary: 'Streamed CSV of the current filter' })
  async export(@Query() query: ListPreregistrationsDto, @Res() res: Response): Promise<void> {
    const stamp = new Date().toISOString().slice(0, 10);
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader(
      'Content-Disposition',
      `attachment; filename="tylo-preregistrations-${stamp}.csv"`,
    );
    // Excel needs the BOM to read UTF-8 names correctly.
    res.write('﻿');

    for await (const chunk of this.preregs.exportRows(query)) {
      // Respect backpressure — a 50k-row export must not balloon the socket
      // buffer on a slow admin connection.
      if (!res.write(chunk)) {
        await new Promise((resolve) => res.once('drain', resolve));
      }
    }
    res.end();
  }

  @Get('preregistrations/:id')
  detail(@Param('id', ParseUUIDPipe) id: string) {
    return this.preregs.detail(id);
  }

  @Roles(AdminRole.owner, AdminRole.admin)
  @Post('preregistrations/:id/documents/review')
  reviewDocument(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ReviewDocumentDto,
    @CurrentAdmin() admin: AuthenticatedAdmin,
  ) {
    return this.preregs.reviewDocument(id, dto.type, dto.decision, admin.adminId, dto.reason);
  }

  @Roles(AdminRole.owner, AdminRole.admin)
  @Post('preregistrations/:id/review')
  reviewApplication(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ReviewApplicationDto,
    @CurrentAdmin() admin: AuthenticatedAdmin,
  ) {
    return this.preregs.reviewApplication(id, dto.decision, admin.adminId, dto.reason);
  }

  // ── analytics ─────────────────────────────────────────────────────────────

  @Get('analytics/overview')
  overview() {
    return this.analytics.overview();
  }

  @Get('analytics/timeseries')
  timeseries(@Query('days', new ParseIntPipe({ optional: true })) days?: number) {
    return this.analytics.timeseries(Math.min(days ?? 30, 180));
  }

  // ── broadcasts ────────────────────────────────────────────────────────────

  @Post('broadcasts/preview')
  @HttpCode(HttpStatus.OK)
  previewBroadcast(@Body() dto: CreateBroadcastDto) {
    return this.broadcasts.preview(dto);
  }

  @Roles(AdminRole.owner, AdminRole.admin)
  @Post('broadcasts')
  sendBroadcast(@Body() dto: CreateBroadcastDto, @CurrentAdmin() admin: AuthenticatedAdmin) {
    return this.broadcasts.send(dto, admin.adminId);
  }

  @Get('broadcasts')
  broadcastHistory() {
    return this.broadcasts.history();
  }
}
