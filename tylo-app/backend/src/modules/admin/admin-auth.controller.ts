import { Body, Controller, HttpCode, HttpStatus, Post, Req } from '@nestjs/common';
import { ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import type { Request } from 'express';

import { AdminAuthService } from './admin-auth.service';
import { AdminLoginDto } from './admin.dto';
import { Public } from '../auth/decorators/public.decorator';

/**
 * The only unauthenticated admin route. Kept separate from AdminController so
 * that controller can carry its guards at class level.
 */
@ApiTags('admin')
@Public()
@Controller({ path: 'admin/auth', version: '1' })
export class AdminAuthController {
  constructor(private readonly auth: AdminAuthService) {}

  @Post('login')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 10, ttl: 900_000 } })
  login(@Body() dto: AdminLoginDto, @Req() req: Request) {
    return this.auth.login(dto.email, dto.password, req.ip);
  }
}
