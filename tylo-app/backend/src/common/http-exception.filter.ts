import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import type { Request, Response } from 'express';

interface ErrorBody {
  statusCode: number;
  code: string;
  message: string;
  details?: unknown;
  requestId?: string;
}

/**
 * One error shape for every failure, so clients branch on `code` rather than
 * parsing prose. Internal details never reach the response body.
 */
@Catch()
export class HttpExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger('HttpException');

  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const res = ctx.getResponse<Response>();
    const req = ctx.getRequest<Request>();

    // A streamed CSV that fails mid-flight has already sent headers; writing
    // a JSON body on top would corrupt the download.
    if (res.headersSent) {
      this.logger.error(`${req.method} ${req.originalUrl} failed after headers sent`);
      res.end();
      return;
    }

    const body = this.toBody(exception);
    body.requestId = res.getHeader('X-Request-Id') as string | undefined;

    if (body.statusCode >= 500) {
      this.logger.error(
        `${req.method} ${req.originalUrl} → ${body.statusCode} ${body.code}`,
        exception instanceof Error ? exception.stack : String(exception),
      );
    }

    res.status(body.statusCode).json(body);
  }

  private toBody(exception: unknown): ErrorBody {
    if (exception instanceof HttpException) {
      const status = exception.getStatus();
      const payload = exception.getResponse();

      if (typeof payload === 'object' && payload !== null) {
        const p = payload as Record<string, unknown>;
        return {
          statusCode: status,
          code: (p.code as string) ?? this.defaultCode(status),
          message: Array.isArray(p.message)
            ? 'Validation failed'
            : ((p.message as string) ?? exception.message),
          details: Array.isArray(p.message) ? p.message : p.details,
        };
      }

      return {
        statusCode: status,
        code: this.defaultCode(status),
        message: String(payload),
      };
    }

    if (exception instanceof Prisma.PrismaClientKnownRequestError) {
      if (exception.code === 'P2002') {
        return {
          statusCode: HttpStatus.CONFLICT,
          code: 'ALREADY_EXISTS',
          message: 'A record with these values already exists',
        };
      }
      if (exception.code === 'P2025') {
        return {
          statusCode: HttpStatus.NOT_FOUND,
          code: 'NOT_FOUND',
          message: 'Resource not found',
        };
      }
    }

    return {
      statusCode: HttpStatus.INTERNAL_SERVER_ERROR,
      code: 'INTERNAL_ERROR',
      message: 'An unexpected error occurred',
    };
  }

  private defaultCode(status: number): string {
    return (
      {
        400: 'BAD_REQUEST',
        401: 'UNAUTHORISED',
        403: 'FORBIDDEN',
        404: 'NOT_FOUND',
        409: 'CONFLICT',
        422: 'UNPROCESSABLE',
        426: 'UPGRADE_REQUIRED',
        429: 'RATE_LIMITED',
      }[status] ?? 'ERROR'
    );
  }
}
