import { Body, Controller, Delete, Get, Patch, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiTags } from '@nestjs/swagger';
import { IsIn, IsString, Matches } from 'class-validator';
import type { Request } from 'express';

import { AccountService } from './account.service';
import {
  CurrentUser,
  type AuthenticatedUser,
} from '../auth/decorators/current-user.decorator';

class LocaleDto {
  @ApiProperty({ enum: ['en', 'es'] })
  @IsIn(['en', 'es'])
  locale!: string;
}

class DeleteAccountDto {
  @ApiProperty({ description: 'must be the literal string DELETE' })
  @IsString()
  @Matches(/^DELETE$/, { message: 'type DELETE to confirm' })
  confirm!: string;
}

@ApiTags('account')
@ApiBearerAuth()
@Controller({ path: 'account', version: '1' })
export class AccountController {
  constructor(private readonly account: AccountService) {}

  @Get('me')
  me(@CurrentUser() user: AuthenticatedUser) {
    return this.account.getProfile(user.accountId);
  }

  @Patch('locale')
  async setLocale(@CurrentUser() user: AuthenticatedUser, @Body() dto: LocaleDto) {
    await this.account.setLocale(user.accountId, dto.locale);
    return { locale: dto.locale };
  }

  @Delete()
  @ApiOperation({
    summary: 'Delete the account — App Store 5.1.1(v). Sessions end immediately.',
  })
  deleteAccount(
    @CurrentUser() user: AuthenticatedUser,
    @Body() _dto: DeleteAccountDto,
    @Req() req: Request,
  ) {
    return this.account.requestDeletion(user.accountId, req.ip);
  }
}
