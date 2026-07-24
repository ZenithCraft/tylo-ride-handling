import { Module } from '@nestjs/common';
import { PreregistrationService } from './preregistration.service';
import { PreregistrationController } from './preregistration.controller';
import { CitiesController } from './cities.controller';
import { ReferralsModule } from '../referrals/referrals.module';

@Module({
  imports: [ReferralsModule],
  controllers: [PreregistrationController, CitiesController],
  providers: [PreregistrationService],
  exports: [PreregistrationService],
})
export class PreregistrationModule {}
