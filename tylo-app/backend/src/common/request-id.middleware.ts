import { Injectable, NestMiddleware } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import type { NextFunction, Request, Response } from 'express';

/**
 * Stamps every response with a correlation id.
 *
 * Middleware, not an interceptor: interceptors run *after* guards, so a
 * request rejected by auth, the throttler or the version gate would carry no
 * id at all — and those are exactly the failures a driver reports. Middleware
 * runs before guards, so even a 401 is traceable back to a log line.
 */
@Injectable()
export class RequestIdMiddleware implements NestMiddleware {
  use(req: Request, res: Response, next: NextFunction): void {
    const id = (req.headers['x-request-id'] as string) || randomUUID();
    res.setHeader('X-Request-Id', id);
    next();
  }
}
