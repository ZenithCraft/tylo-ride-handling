import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { PassportModule } from '@nestjs/passport';

import { AdminController } from './admin.controller';
import { AdminAuthController } from './admin-auth.controller';
import { AdminAuthService } from './admin-auth.service';
import { AdminPreregistrationsService } from './admin-preregistrations.service';
import { AdminAnalyticsService } from './admin-analytics.service';
import { AdminBroadcastsService } from './admin-broadcasts.service';
import { AdminJwtStrategy } from './admin.decorators';

@Module({
  imports: [PassportModule, JwtModule.register({})],
  controllers: [AdminAuthController, AdminController],
  providers: [
    AdminAuthService,
    AdminPreregistrationsService,
    AdminAnalyticsService,
    AdminBroadcastsService,
    AdminJwtStrategy,
  ],
})
export class AdminModule {}
