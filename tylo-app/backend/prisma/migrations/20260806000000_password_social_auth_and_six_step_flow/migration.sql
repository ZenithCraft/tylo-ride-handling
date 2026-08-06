-- Password + social sign-in, and the six-step driver flow from the design.
--
-- Enum values are added first and used nowhere in this file. Postgres allows
-- ALTER TYPE ... ADD VALUE inside a transaction (which is how Prisma runs a
-- migration) only when the new value is not referenced by the same
-- transaction, so any backfill that needs them has to be a later migration.

-- ─── enums ──────────────────────────────────────────────────────────────────

-- The intro screen owns no server state, so five tracked steps render as
-- "Step N of 6" in the app. 'review' is deliberately left in place: dropping a
-- value means rebuilding the type and the completedSteps array column with it.
ALTER TYPE "OnboardingStep" ADD VALUE IF NOT EXISTS 'license';
ALTER TYPE "OnboardingStep" ADD VALUE IF NOT EXISTS 'verification';

ALTER TYPE "DocumentType" ADD VALUE IF NOT EXISTS 'inspection';

DO $$ BEGIN
  CREATE TYPE "AccountTokenPurpose" AS ENUM ('email_verification', 'password_reset');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  CREATE TYPE "AuthProvider" AS ENUM ('password', 'apple', 'google');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ─── identity ───────────────────────────────────────────────────────────────

ALTER TABLE "accounts"
  ADD COLUMN IF NOT EXISTS "passwordHash" TEXT,
  ADD COLUMN IF NOT EXISTS "fullName"     TEXT,
  ADD COLUMN IF NOT EXISTS "appleSub"     TEXT,
  ADD COLUMN IF NOT EXISTS "googleSub"    TEXT;

-- Partial: a unique index over a nullable column would otherwise be fine in
-- Postgres (NULLs do not collide), but being explicit keeps the intent obvious
-- and keeps the index small while almost every row is null.
CREATE UNIQUE INDEX IF NOT EXISTS "accounts_appleSub_key"
  ON "accounts" ("appleSub") WHERE "appleSub" IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS "accounts_googleSub_key"
  ON "accounts" ("googleSub") WHERE "googleSub" IS NOT NULL;

CREATE TABLE IF NOT EXISTS "account_tokens" (
  "id"         UUID                  NOT NULL,
  "accountId"  UUID                  NOT NULL,
  "purpose"    "AccountTokenPurpose" NOT NULL,
  "tokenHash"  TEXT                  NOT NULL,
  "expiresAt"  TIMESTAMP(3)          NOT NULL,
  "consumedAt" TIMESTAMP(3),
  "createdAt"  TIMESTAMP(3)          NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "ip"         TEXT,
  CONSTRAINT "account_tokens_pkey" PRIMARY KEY ("id")
);

DO $$ BEGIN
  ALTER TABLE "account_tokens"
    ADD CONSTRAINT "account_tokens_accountId_fkey"
    FOREIGN KEY ("accountId") REFERENCES "accounts"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS "account_tokens_tokenHash_key"
  ON "account_tokens" ("tokenHash");
CREATE INDEX IF NOT EXISTS "account_tokens_accountId_purpose_consumedAt_idx"
  ON "account_tokens" ("accountId", "purpose", "consumedAt");
CREATE INDEX IF NOT EXISTS "account_tokens_expiresAt_idx"
  ON "account_tokens" ("expiresAt");

-- ─── application data ───────────────────────────────────────────────────────

ALTER TABLE "preregistrations"
  ADD COLUMN IF NOT EXISTS "address" TEXT;

ALTER TABLE "vehicles"
  ADD COLUMN IF NOT EXISTS "category"          TEXT,
  ADD COLUMN IF NOT EXISTS "passengerCapacity" INTEGER;
