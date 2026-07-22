import { INestApplication, ValidationPipe, VersioningType } from '@nestjs/common';
import helmet from 'helmet';

import { HttpExceptionFilter } from './common/http-exception.filter';
import type { AppConfig } from './config/configuration';

/**
 * The single place the HTTP pipeline is configured.
 *
 * `main.ts` and the integration tests both call this, so the tests exercise
 * the real prefix, versioning, validation and error handling rather than an
 * approximation that can drift.
 */
export function configureApp(app: INestApplication, config: AppConfig): INestApplication {
  app.use(helmet());
  app.enableCors({
    // Flutter web and Next.js dev servers pick an arbitrary port on each run,
    // so pinning an exact origin list makes local development a guessing game.
    // Outside production any loopback origin is accepted; in production the
    // configured allow-list is the only thing that works.
    origin: config.isProduction
      ? config.corsOrigins
      : (origin, callback) => {
          const isLoopback =
            !origin || /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin);
          callback(null, isLoopback || config.corsOrigins.includes(origin));
        },
    credentials: true,
    exposedHeaders: ['X-Request-Id'],
  });

  app.setGlobalPrefix(config.API_PREFIX, { exclude: ['health', 'health/ready'] });
  app.enableVersioning({ type: VersioningType.URI, defaultVersion: '1' });

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
      transformOptions: { enableImplicitConversion: true },
    }),
  );
  app.useGlobalFilters(new HttpExceptionFilter());

  return app;
}
