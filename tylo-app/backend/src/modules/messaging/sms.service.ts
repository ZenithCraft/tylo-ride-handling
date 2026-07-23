import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { AppConfig } from '../../config/configuration';

export interface SmsSender {
  send(to: string, body: string): Promise<void>;
}

/**
 * SMS is an adapter because the provider is an open commercial decision — no
 * SMS vendor appears in any TYLO contract document, yet OTP gates every
 * registration. `console` unblocks all development; swapping to Twilio is one
 * class and one env var.
 */
@Injectable()
export class SmsService implements SmsSender, OnModuleInit {
  private readonly logger = new Logger(SmsService.name);
  private sender!: SmsSender;

  constructor(private readonly config: ConfigService<AppConfig, true>) {}

  onModuleInit(): void {
    const provider = this.config.get('SMS_PROVIDER', { infer: true });

    switch (provider) {
      case 'twilio':
        this.sender = new TwilioSender(this.config);
        break;
      case 'sns':
        this.sender = new SnsSender();
        break;
      default:
        this.sender = new ConsoleSender(this.logger);
    }

    this.logger.log(`SMS provider: ${provider}`);
  }

  send(to: string, body: string): Promise<void> {
    return this.sender.send(to, body);
  }
}

class ConsoleSender implements SmsSender {
  constructor(private readonly logger: Logger) {}

  send(to: string, body: string): Promise<void> {
    this.logger.warn(`[SMS→${to}] ${body}`);
    return Promise.resolve();
  }
}

class TwilioSender implements SmsSender {
  constructor(private readonly config: ConfigService<AppConfig, true>) {}

  async send(to: string, body: string): Promise<void> {
    const sid = this.config.get('TWILIO_ACCOUNT_SID', { infer: true });
    const token = this.config.get('TWILIO_AUTH_TOKEN', { infer: true });
    const from = this.config.get('TWILIO_FROM_NUMBER', { infer: true });

    if (!sid || !token || !from) {
      throw new Error('Twilio credentials are not fully configured');
    }

    const res = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`,
      {
        method: 'POST',
        headers: {
          Authorization: `Basic ${Buffer.from(`${sid}:${token}`).toString('base64')}`,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: new URLSearchParams({ To: to, Body: body, From: from }),
      },
    );

    if (!res.ok) {
      throw new Error(`Twilio send failed: ${res.status} ${await res.text()}`);
    }
  }
}

class SnsSender implements SmsSender {
  send(): Promise<void> {
    return Promise.reject(new Error('SNS sender not implemented — use SMS_PROVIDER=twilio'));
  }
}
