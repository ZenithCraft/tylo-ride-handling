import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { AppConfig } from '../../config/configuration';

@Injectable()
export class EmailService {
  private readonly logger = new Logger(EmailService.name);

  constructor(private readonly config: ConfigService<AppConfig, true>) {}

  send(to: string, subject: string, body: string): Promise<void> {
    const provider = this.config.get('EMAIL_PROVIDER', { infer: true });

    if (provider === 'console') {
      this.logger.warn(`[EMAIL→${to}] ${subject}\n${body}`);
      return Promise.resolve();
    }

    return Promise.reject(new Error('SES email sender not implemented'));
  }
}
