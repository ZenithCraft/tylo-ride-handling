import { CanActivate, ExecutionContext, HttpException, Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as semver from 'semver';
import type { Request } from 'express';

import type { AppConfig } from '../config/configuration';

/** Nest's HttpStatus enum has no 426 member. */
const HTTP_UPGRADE_REQUIRED = 426;

/**
 * Forced-upgrade gate.
 *
 * Mobile clients live on devices for months, so several app generations call
 * the API at once. When a release breaks compatibility, raising
 * MIN_APP_VERSION turns every old client's next request into a 426 that the
 * app renders as the UpdateRequired screen — no store push required.
 *
 * The header is advisory: a request without it (admin panel, curl, health
 * probe) passes through, because only the mobile client sends it.
 */
@Injectable()
export class AppVersionGuard implements CanActivate {
  constructor(private readonly config: ConfigService<AppConfig, true>) {}

  canActivate(context: ExecutionContext): boolean {
    if (context.getType() !== 'http') return true;

    const req = context.switchToHttp().getRequest<Request>();
    const raw = req.headers['x-app-version'];
    if (!raw || typeof raw !== 'string') return true;

    const version = semver.coerce(raw);
    const minimum = this.config.get('MIN_APP_VERSION', { infer: true });

    // An unparseable header is a client bug, not a reason to lock a driver
    // out of an app they cannot update mid-flight.
    if (!version) return true;

    if (semver.lt(version, minimum)) {
      throw new HttpException(
        {
          code: 'UPGRADE_REQUIRED',
          message: 'Please update TYLO to continue.',
          details: { minimumVersion: minimum, yourVersion: raw },
        },
        HTTP_UPGRADE_REQUIRED,
      );
    }

    return true;
  }
}
