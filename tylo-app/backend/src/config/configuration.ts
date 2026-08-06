import { z } from 'zod';

/**
 * Environment variables are strings, and `z.coerce.boolean()` follows
 * JavaScript truthiness — so the string "false" would parse as `true`, which
 * is exactly backwards for a flag someone explicitly disabled.
 */
const envBoolean = (defaultValue: boolean) =>
  z
    .enum(['true', 'false', '1', '0'])
    .default(defaultValue ? 'true' : 'false')
    .transform((v) => v === 'true' || v === '1');

/**
 * Fail-fast configuration. The process refuses to boot on a missing or
 * malformed variable rather than throwing at the first request that needs it.
 */
const schema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'staging', 'production']).default('development'),
  PORT: z.coerce.number().int().positive().default(3000),
  API_PREFIX: z.string().default('api'),
  CORS_ORIGINS: z.string().default('http://localhost:3001'),

  DATABASE_URL: z.string().url(),
  REDIS_URL: z.string().url().default('redis://localhost:6379'),

  JWT_ACCESS_SECRET: z.string().min(32),
  JWT_REFRESH_SECRET: z.string().min(32),
  JWT_ACCESS_TTL: z.string().default('15m'),
  JWT_REFRESH_TTL_DAYS: z.coerce.number().int().positive().default(60),

  OTP_TTL_SECONDS: z.coerce.number().int().positive().default(300),
  OTP_MAX_ATTEMPTS: z.coerce.number().int().positive().default(5),
  OTP_LENGTH: z.coerce.number().int().min(4).max(8).default(6),

  /** `console` prints the code to stdout — development only */
  SMS_PROVIDER: z.enum(['console', 'twilio', 'sns']).default('console'),
  TWILIO_ACCOUNT_SID: z.string().optional(),
  TWILIO_AUTH_TOKEN: z.string().optional(),
  TWILIO_FROM_NUMBER: z.string().optional(),

  EMAIL_PROVIDER: z.enum(['console', 'ses']).default('console'),
  EMAIL_FROM: z.string().default('no-reply@tylo.app'),

  /**
   * `local` writes uploads to disk and serves the presigned URLs from this
   * API instead of S3. Development only — it exists so document upload is
   * testable without Docker, MinIO or AWS credentials, the same way
   * SMS_PROVIDER=console makes OTP testable without Twilio.
   */
  STORAGE_PROVIDER: z.enum(['s3', 'local']).default('s3'),
  LOCAL_STORAGE_DIR: z.string().default('.uploads'),
  /** How the app reaches this API — used to build local upload URLs. */
  PUBLIC_BASE_URL: z.string().default('http://localhost:3000'),

  S3_BUCKET: z.string(),
  S3_REGION: z.string().default('us-east-1'),
  /** set for MinIO/LocalStack in development */
  S3_ENDPOINT: z.string().url().optional(),
  S3_FORCE_PATH_STYLE: envBoolean(false),
  AWS_ACCESS_KEY_ID: z.string().optional(),
  AWS_SECRET_ACCESS_KEY: z.string().optional(),
  UPLOAD_MAX_BYTES: z.coerce.number().int().positive().default(5 * 1024 * 1024),
  PRESIGN_TTL_SECONDS: z.coerce.number().int().positive().default(300),

  PUSH_PROVIDER: z.enum(['console', 'fcm']).default('console'),
  FIREBASE_SERVICE_ACCOUNT_JSON: z.string().optional(),

  /**
   * Routes Prisma through a node-postgres driver adapter instead of the Rust
   * query engine. Development only — the engine aborts with SIGILL on some
   * CPUs (restricted VM instruction sets), which would otherwise make it
   * impossible to run the API locally on those machines.
   */
  PRISMA_DRIVER_ADAPTER: envBoolean(false),

  /** clients older than this are refused with 426 */
  MIN_APP_VERSION: z.string().default('1.0.0'),
  ACCOUNT_PURGE_DAYS: z.coerce.number().int().positive().default(30),

  /** Where the link in a verification or reset email points. */
  APP_LINK_BASE_URL: z.string().default('https://links.tylo.app'),
  /** Deliberately short: a mailbox is a weaker credential than a password. */
  EMAIL_VERIFICATION_TTL_HOURS: z.coerce.number().int().positive().default(24),
  PASSWORD_RESET_TTL_MINUTES: z.coerce.number().int().positive().default(30),

  /** Apple and Google client identifiers, used as the expected `aud` claim. */
  APPLE_CLIENT_IDS: z.string().default(''),
  GOOGLE_CLIENT_IDS: z.string().default(''),
});

export type AppConfig = z.infer<typeof schema> & {
  isProduction: boolean;
  corsOrigins: string[];
};

export function loadConfiguration(): AppConfig {
  const parsed = schema.safeParse(process.env);

  if (!parsed.success) {
    const issues = parsed.error.issues
      .map((i) => `  ${i.path.join('.')}: ${i.message}`)
      .join('\n');
    throw new Error(`Invalid environment configuration:\n${issues}`);
  }

  const env = parsed.data;

  // Guard-rails a type check cannot express. SOW §11 requires production keys
  // only in production and sandbox everywhere else; these stop the inverse
  // mistake — development stubs reaching production.
  if (env.NODE_ENV === 'production') {
    if (env.SMS_PROVIDER === 'console') {
      throw new Error('SMS_PROVIDER=console is not permitted in production');
    }
    if (env.PUSH_PROVIDER === 'console') {
      throw new Error('PUSH_PROVIDER=console is not permitted in production');
    }
    if (env.EMAIL_PROVIDER === 'console') {
      throw new Error('EMAIL_PROVIDER=console is not permitted in production');
    }
    if (env.S3_ENDPOINT) {
      throw new Error('S3_ENDPOINT override is not permitted in production');
    }
    if (env.PRISMA_DRIVER_ADAPTER) {
      throw new Error('PRISMA_DRIVER_ADAPTER is a development-only escape hatch');
    }
    if (env.STORAGE_PROVIDER === 'local') {
      throw new Error('STORAGE_PROVIDER=local is not permitted in production');
    }
  }

  return {
    ...env,
    isProduction: env.NODE_ENV === 'production',
    corsOrigins: env.CORS_ORIGINS.split(',').map((s) => s.trim()).filter(Boolean),
  };
}
