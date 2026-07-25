import {
  Body,
  Controller,
  Delete,
  HttpCode,
  HttpStatus,
  Param,
  Post,
} from '@nestjs/common';
import { ApiBearerAuth, ApiProperty, ApiTags } from '@nestjs/swagger';
import { Platform } from '@prisma/client';
import { IsEnum, IsOptional, IsString, Length } from 'class-validator';

import { PrismaService } from '../../common/prisma/prisma.service';
import {
  CurrentUser,
  type AuthenticatedUser,
} from '../auth/decorators/current-user.decorator';

class RegisterDeviceDto {
  @ApiProperty()
  @IsString()
  @Length(10, 4096)
  token!: string;

  @ApiProperty({ enum: Platform })
  @IsEnum(Platform)
  platform!: Platform;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @Length(2, 8)
  locale?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @Length(1, 20)
  appVersion?: string;
}

@ApiTags('devices')
@ApiBearerAuth()
@Controller({ path: 'devices', version: '1' })
export class DevicesController {
  constructor(private readonly prisma: PrismaService) {}

  @Post()
  @HttpCode(HttpStatus.NO_CONTENT)
  async register(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: RegisterDeviceDto,
  ): Promise<void> {
    // A token migrates between accounts when a phone changes hands, so the
    // upsert reassigns rather than failing the unique constraint.
    await this.prisma.deviceToken.upsert({
      where: { token: dto.token },
      create: {
        accountId: user.accountId,
        token: dto.token,
        platform: dto.platform,
        locale: dto.locale ?? 'en',
        appVersion: dto.appVersion,
      },
      update: {
        accountId: user.accountId,
        platform: dto.platform,
        locale: dto.locale ?? 'en',
        appVersion: dto.appVersion,
        lastSeenAt: new Date(),
        disabledAt: null,
      },
    });
  }

  @Delete(':token')
  @HttpCode(HttpStatus.NO_CONTENT)
  async unregister(
    @CurrentUser() user: AuthenticatedUser,
    @Param('token') token: string,
  ): Promise<void> {
    await this.prisma.deviceToken.deleteMany({
      where: { token, accountId: user.accountId },
    });
  }
}
