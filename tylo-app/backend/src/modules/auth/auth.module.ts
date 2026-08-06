import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { PassportModule } from '@nestjs/passport';
import { APP_GUARD } from '@nestjs/core';

import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';
import { OtpService } from './otp.service';
import { PasswordService } from './password.service';
import { SocialService } from './social.service';
import { JwtStrategy } from './strategies/jwt.strategy';
import { JwtAuthGuard } from './guards/jwt-auth.guard';
import { MessagingModule } from '../messaging/messaging.module';
import { ReferralsModule } from '../referrals/referrals.module';

@Module({
  imports: [PassportModule, JwtModule.register({}), ReferralsModule, MessagingModule],
  controllers: [AuthController],
  providers: [
    AuthService,
    OtpService,
    PasswordService,
    SocialService,
    JwtStrategy,
    { provide: APP_GUARD, useClass: JwtAuthGuard },
  ],
  exports: [AuthService, PasswordService],
})
export class AuthModule {}
