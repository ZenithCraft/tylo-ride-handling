import {
  Controller,
  Get,
  NotFoundException,
  Param,
  Put,
  Req,
  Res,
  OnModuleInit,
  Logger,
  HttpCode,
  HttpStatus,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { ApiExcludeController } from '@nestjs/swagger';
import type { Request, Response } from 'express';

import { StorageService } from './storage.service';
import { Public } from '../auth/decorators/public.decorator';
import type { AppConfig } from '../../config/configuration';

/**
 * Stands in for S3 when `STORAGE_PROVIDER=local`.
 *
 * Document upload is a three-step flow — presign, PUT the bytes, confirm —
 * and without a storage backend the middle step has nowhere to go. Rather
 * than requiring Docker and MinIO just to click through onboarding, this
 * accepts the PUT and writes to disk. The client code path is identical, so
 * what gets tested locally is what runs against S3.
 *
 * The routes only exist when local storage is enabled, and the config layer
 * refuses `local` in production.
 */
@ApiExcludeController()
@Public()
@Controller({ path: 'dev-storage', version: '1' })
export class DevStorageController implements OnModuleInit {
  private readonly logger = new Logger(DevStorageController.name);

  constructor(
    private readonly storage: StorageService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  onModuleInit(): void {
    if (this.config.get('STORAGE_PROVIDER', { infer: true }) === 'local') {
      this.logger.warn('dev-storage endpoints are live — development only');
    }
  }

  private assertEnabled(): void {
    if (this.config.get('STORAGE_PROVIDER', { infer: true }) !== 'local') {
      throw new NotFoundException({ code: 'NOT_FOUND' });
    }
  }

  @Put(':key')
  @HttpCode(HttpStatus.OK)
  async upload(@Param('key') key: string, @Req() req: Request): Promise<{ ok: true }> {
    this.assertEnabled();

    // Express's JSON parser ignores image/* and application/pdf, so the raw
    // stream is still intact here.
    const chunks: Buffer[] = [];
    const max = this.config.get('UPLOAD_MAX_BYTES', { infer: true });
    let total = 0;

    await new Promise<void>((resolve, reject) => {
      req.on('data', (chunk: Buffer) => {
        total += chunk.length;
        if (total > max) {
          reject(new Error('upload exceeds UPLOAD_MAX_BYTES'));
          req.destroy();
          return;
        }
        chunks.push(chunk);
      });
      req.on('end', resolve);
      req.on('error', reject);
    });

    await this.storage.writeLocal(decodeURIComponent(key), Buffer.concat(chunks));
    this.logger.log(`stored ${total} bytes at ${decodeURIComponent(key)}`);
    return { ok: true };
  }

  @Get(':key')
  async download(@Param('key') key: string, @Res() res: Response): Promise<void> {
    this.assertEnabled();

    try {
      const body = await this.storage.readLocal(decodeURIComponent(key));
      res.setHeader('Content-Type', 'application/octet-stream');
      res.send(body);
    } catch {
      throw new NotFoundException({ code: 'OBJECT_NOT_FOUND' });
    }
  }
}
