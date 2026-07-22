import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PrismaClient } from '@prisma/client';

import type { AppConfig } from '../../config/configuration';

/** Closed on shutdown when the driver adapter is in use. */
interface ClosablePool {
  end(): Promise<void>;
}

/**
 * Builds a node-postgres driver adapter.
 *
 * `pg` and `@prisma/adapter-pg` are devDependencies and are required lazily,
 * so a production image built with `npm ci --omit=dev` never tries to resolve
 * them. The config layer already refuses to enable this outside development.
 */
function createPgAdapter(databaseUrl: string): { adapter: unknown; pool: ClosablePool } {
  /* eslint-disable @typescript-eslint/no-require-imports, @typescript-eslint/no-var-requires, @typescript-eslint/no-unsafe-assignment, @typescript-eslint/no-unsafe-member-access, @typescript-eslint/no-unsafe-call */
  const { Pool } = require('pg');
  const { PrismaPg } = require('@prisma/adapter-pg');
  const pool = new Pool({ connectionString: databaseUrl });
  return { adapter: new PrismaPg(pool), pool: pool as ClosablePool };
  /* eslint-enable */
}

@Injectable()
export class PrismaService extends PrismaClient implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(PrismaService.name);
  private readonly pool?: ClosablePool;
  private readonly usingAdapter: boolean;

  constructor(config: ConfigService<AppConfig, true>) {
    const useAdapter = config.get('PRISMA_DRIVER_ADAPTER', { infer: true });

    if (useAdapter) {
      const { adapter, pool } = createPgAdapter(
        config.get('DATABASE_URL', { infer: true }),
      );
      super({ adapter } as ConstructorParameters<typeof PrismaClient>[0]);
      this.pool = pool;
    } else {
      super();
    }

    this.usingAdapter = useAdapter;
  }

  async onModuleInit(): Promise<void> {
    await this.$connect();
    this.logger.log(
      this.usingAdapter
        ? 'database connected (driver adapter — development only)'
        : 'database connected',
    );
  }

  async onModuleDestroy(): Promise<void> {
    await this.$disconnect();
    await this.pool?.end();
  }
}
