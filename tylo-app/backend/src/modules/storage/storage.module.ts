import { Global, Module } from '@nestjs/common';
import { StorageService } from './storage.service';
import { DevStorageController } from './dev-storage.controller';

@Global()
@Module({
  // The controller is always registered but 404s unless STORAGE_PROVIDER is
  // `local`, which the config refuses in production.
  controllers: [DevStorageController],
  providers: [StorageService],
  exports: [StorageService],
})
export class StorageModule {}
