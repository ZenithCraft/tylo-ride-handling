import { MiddlewareConsumer, Module, NestModule } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { ScheduleModule } from '@nestjs/schedule';
import { ThrottlerModule, ThrottlerGuard } from '@nestjs/throttler';
import { APP_GUARD } from '@nestjs/core';

import { loadConfiguration } from './config/configuration';
import { PrismaModule } from './common/prisma/prisma.module';
import { RequestIdMiddleware } from './common/request-id.middleware';
import { AppVersionGuard } from './common/app-version.guard';
import { HealthController } from './common/health.controller';
import { MessagingModule } from './modules/messaging/messaging.module';
import { StorageModule } from './modules/storage/storage.module';
import { NotificationsModule } from './modules/notifications/notifications.module';
import { AuthModule } from './modules/auth/auth.module';
import { PreregistrationModule } from './modules/preregistration/preregistration.module';
import { DocumentsModule } from './modules/documents/documents.module';
import { ReferralsModule } from './modules/referrals/referrals.module';
import { DevicesModule } from './modules/devices/devices.module';
import { AccountModule } from './modules/account/account.module';
import { AdminModule } from './modules/admin/admin.module';
import { AppConfigModule } from './modules/app-config/app-config.module';
import { MaintenanceModule } from './modules/maintenance/maintenance.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true, load: [loadConfiguration], cache: true }),
    ScheduleModule.forRoot(),
    // Baseline limiter; sensitive routes tighten it with @Throttle().
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 120 }]),

    PrismaModule,
    MessagingModule,
    StorageModule,
    NotificationsModule,

    AuthModule,
    PreregistrationModule,
    DocumentsModule,
    ReferralsModule,
    DevicesModule,
    AccountModule,
    AdminModule,
    AppConfigModule,
    MaintenanceModule,
  ],
  controllers: [HealthController],
  providers: [
    { provide: APP_GUARD, useClass: ThrottlerGuard },
    // Order matters: the version gate runs before auth so an unsupported
    // client gets 426 rather than a confusing 401.
    { provide: APP_GUARD, useClass: AppVersionGuard },
  ],
})
export class AppModule implements NestModule {
  configure(consumer: MiddlewareConsumer): void {
    // Middleware rather than an interceptor — see RequestIdMiddleware. Guards
    // reject before interceptors run, and a rejected request is exactly the
    // one that needs a correlation id.
    consumer.apply(RequestIdMiddleware).forRoutes('*');
  }
}
