import { Module } from '@nestjs/common';
import { MaintenanceService } from './maintenance.service';
import { AccountModule } from '../account/account.module';

@Module({
  imports: [AccountModule],
  providers: [MaintenanceService],
})
export class MaintenanceModule {}
