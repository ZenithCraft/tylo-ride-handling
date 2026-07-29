/**
 * Applies every migration to a real PostgreSQL engine and asserts the schema
 * behaves as intended.
 *
 * `prisma migrate deploy` cannot drive PGlite (its schema engine expects
 * several concurrent connections; PGlite serves one), so the .sql files are
 * executed directly. That is the stricter test anyway — it runs exactly the
 * bytes that ship, in filename order, the way `migrate deploy` would in CI.
 */
const fs = require('node:fs');
const path = require('node:path');

const MIGRATIONS_DIR = path.join(__dirname, '..', 'prisma', 'migrations');

let failures = 0;

function check(label, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected);
  console.log(`${ok ? '  ok  ' : '  FAIL'} ${label}`);
  if (!ok) {
    console.log(`        expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
    failures++;
  }
}

async function main() {
  const { PGlite } = await import('@electric-sql/pglite');
  const db = await PGlite.create();

  const migrations = fs
    .readdirSync(MIGRATIONS_DIR)
    .filter((d) => fs.statSync(path.join(MIGRATIONS_DIR, d)).isDirectory())
    .sort();

  console.log('applying migrations');
  for (const dir of migrations) {
    const sql = fs.readFileSync(path.join(MIGRATIONS_DIR, dir, 'migration.sql'), 'utf8');
    await db.exec(sql);
    console.log(`  ok   ${dir}`);
  }

  console.log('\nschema');
  const tables = await db.query(`
    SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename
  `);
  check('all 14 tables created', tables.rows.map((r) => r.tablename), [
    'accounts',
    'admin_users',
    'audit_logs',
    'broadcasts',
    'cities',
    'device_tokens',
    'documents',
    'idempotency_keys',
    'otp_challenges',
    'preregistrations',
    'referral_codes',
    'referral_redemptions',
    'sessions',
    'vehicles',
  ]);

  const enums = await db.query(`
    SELECT typname FROM pg_type WHERE typtype = 'e' ORDER BY typname
  `);
  check(
    'enum types created',
    enums.rows.map((r) => r.typname),
    [
      'AccountStatus',
      'ActorType',
      'AdminRole',
      'DocumentStatus',
      'DocumentType',
      'OnboardingStep',
      'OtpChannel',
      'Platform',
      'PreregStatus',
    ],
  );

  // The bug this migration was rewritten to fix: with is_called = true the
  // first driver would have been handed waitlist #2.
  console.log('\nwaitlist sequence');
  const first = await db.query(`SELECT nextval('waitlist_number_seq') AS n`);
  check('first driver gets #1', Number(first.rows[0].n), 1);

  const second = await db.query(`SELECT nextval('waitlist_number_seq') AS n`);
  check('second driver gets #2', Number(second.rows[0].n), 2);

  // Round-trip a real application through the constrained columns.
  console.log('\nconstraints');
  await db.exec(`
    INSERT INTO cities (id, slug, name, state, timezone, active)
    VALUES ('11111111-1111-4111-8111-111111111111', 'miami-dade', 'Miami-Dade', 'FL', 'America/New_York', true);

    INSERT INTO accounts (id, phone, status, locale, "createdAt", "updatedAt")
    VALUES ('22222222-2222-4222-8222-222222222222', '+13055551234', 'active', 'en', now(), now());

    INSERT INTO preregistrations
      (id, "accountId", "firstName", "lastName", "cityId", status, "nextStep", "completedSteps", "createdAt", "updatedAt")
    VALUES
      ('33333333-3333-4333-8333-333333333333', '22222222-2222-4222-8222-222222222222',
       'Ada', 'Lovelace', '11111111-1111-4111-8111-111111111111',
       'draft', 'personal_info', ARRAY['personal_info']::"OnboardingStep"[], now(), now());
  `);

  // Asserted in SQL rather than on the returned value: drivers differ in how
  // they deserialise an enum array (PGlite hands back the literal
  // `{personal_info}`), and the question here is whether Postgres stored it
  // correctly, not how a client renders it.
  const prereg = await db.query(`
    SELECT array_length("completedSteps", 1) AS len,
           "completedSteps"[1]::text        AS first_step,
           status::text                     AS status
    FROM preregistrations
  `);
  check('enum array stores one element', Number(prereg.rows[0].len), 1);
  check('enum array element round-trips', prereg.rows[0].first_step, 'personal_info');
  check('status default', prereg.rows[0].status, 'draft');

  // one application per account
  let duplicateRejected = false;
  try {
    await db.exec(`
      INSERT INTO preregistrations (id, "accountId", status, "createdAt", "updatedAt")
      VALUES ('44444444-4444-4444-8444-444444444444', '22222222-2222-4222-8222-222222222222', 'draft', now(), now())
    `);
  } catch {
    duplicateRejected = true;
  }
  check('accountId is unique on preregistrations', duplicateRejected, true);

  // one document per (application, type)
  await db.exec(`
    INSERT INTO documents (id, "preregistrationId", type, status, "createdAt", "updatedAt")
    VALUES ('55555555-5555-4555-8555-555555555555', '33333333-3333-4333-8333-333333333333', 'license', 'missing', now(), now())
  `);
  let dupDocRejected = false;
  try {
    await db.exec(`
      INSERT INTO documents (id, "preregistrationId", type, status, "createdAt", "updatedAt")
      VALUES ('66666666-6666-4666-8666-666666666666', '33333333-3333-4333-8333-333333333333', 'license', 'missing', now(), now())
    `);
  } catch {
    dupDocRejected = true;
  }
  check('(preregistrationId, type) is unique on documents', dupDocRejected, true);

  // Deleting an account must take the application and its documents with it —
  // this is what makes the purge job compliant rather than aspirational.
  await db.exec(`DELETE FROM accounts WHERE id = '22222222-2222-4222-8222-222222222222'`);
  const orphans = await db.query(`
    SELECT
      (SELECT count(*) FROM preregistrations)::int AS preregs,
      (SELECT count(*) FROM documents)::int AS docs
  `);
  check('account delete cascades to application', orphans.rows[0].preregs, 0);
  check('account delete cascades to documents', orphans.rows[0].docs, 0);

  // The analytics timeseries relies on generate_series joined to a date cast;
  // if that query is malformed the admin dashboard breaks, not the API.
  console.log('\nanalytics query');
  const ts = await db.query(`
    SELECT d::date AS day, COUNT(c.id) AS created
    FROM generate_series(CURRENT_DATE - 6, CURRENT_DATE, '1 day') AS d
    LEFT JOIN preregistrations c ON c."createdAt"::date = d::date
    GROUP BY d ORDER BY d ASC
  `);
  check('timeseries returns 7 zero-filled days', ts.rows.length, 7);

  await db.close();

  console.log(`\n${failures === 0 ? 'PASS' : `FAIL — ${failures} check(s)`}`);
  process.exit(failures === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('ERROR:', e.message);
  process.exit(1);
});
