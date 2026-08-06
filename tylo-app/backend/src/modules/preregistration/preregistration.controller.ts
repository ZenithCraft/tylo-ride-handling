import { Body, Controller, Get, Post, Put } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';

import { PreregistrationService } from './preregistration.service';
import { PersonalInfoDto, VehicleInfoDto } from './dto/preregistration.dto';
import {
  CurrentUser,
  type AuthenticatedUser,
} from '../auth/decorators/current-user.decorator';

@ApiTags('preregistration')
@ApiBearerAuth()
@Controller({ path: 'preregistration', version: '1' })
export class PreregistrationController {
  constructor(private readonly service: PreregistrationService) {}

  @Get('me')
  @ApiOperation({
    summary:
      'Application state — the client routes off this. Called on every session restore.',
  })
  me(@CurrentUser() user: AuthenticatedUser) {
    return this.service.getState(user.accountId);
  }

  @Put('personal-info')
  savePersonalInfo(@CurrentUser() user: AuthenticatedUser, @Body() dto: PersonalInfoDto) {
    return this.service.savePersonalInfo(user.accountId, dto);
  }

  @Put('vehicle')
  saveVehicle(@CurrentUser() user: AuthenticatedUser, @Body() dto: VehicleInfoDto) {
    return this.service.saveVehicle(user.accountId, dto);
  }

  @Post('verification/acknowledge')
  @ApiOperation({
    summary:
      'Marks the verification step seen. Records no consent — Checkr and DIDIT run in the main app, and a consent captured before the process it authorises is a liability.',
  })
  acknowledgeVerification(@CurrentUser() user: AuthenticatedUser) {
    return this.service.acknowledgeVerification(user.accountId);
  }

  @Post('submit')
  @ApiOperation({ summary: 'Submit the application and claim a waitlist position' })
  submit(@CurrentUser() user: AuthenticatedUser) {
    return this.service.submit(user.accountId);
  }
}
