/**
 * End-to-end pre-registration flow against a real PostgreSQL server.
 *
 * The mocked integration spec proves the HTTP surface; this proves the layer
 * underneath it — Prisma's generated SQL, the raw `nextval` behind waitlist
 * positions, unique constraints, cascades and groupBy — none of which a mock
 * can tell you anything about.
 *
 *   DATABASE_URL=postgresql://tylo:tylo@127.0.0.1:5432/tylo_dev \
 *     node scripts/e2e-preregistration.js
 */
// The real shipped client, driven through the same driver adapter the API
// uses when PRISMA_DRIVER_ADAPTER is set. No separate test schema, so the
// models under test cannot drift from the ones that ship.
const { PrismaClient } = require('@prisma/client');
const { PrismaPg } = require('@prisma/adapter-pg');
const { Pool } = require('pg');

const pool = new Pool({ connectionString: process.env.DATABASE_URL });
const prisma = new PrismaClient({ adapter: new PrismaPg(pool) });
let failures = 0;

function check(label, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected);
  console.log(`  ${ok ? 'ok  ' : 'FAIL'} ${label}`);
  if (!ok) {
    console.log(`       expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
    failures++;
  }
}

/** Start from a known state so the script is re-runnable. */
async function reset() {
  await prisma.$executeRawUnsafe(`
    TRUNCATE TABLE
      referral_redemptions, referral_codes, documents, vehicles,
      preregistrations, device_tokens, sessions, otp_challenges,
      broadcasts, audit_logs, admin_users, accounts, cities
    RESTART IDENTITY CASCADE
  `);
  await prisma.$executeRawUnsafe(`SELECT setval('waitlist_number_seq', 1, false)`);
}

async function main() {
  await prisma.$connect();
  console.log(`connected: ${process.env.DATABASE_URL?.replace(/:[^:@]*@/, ':***@')}\n`);
  await reset();

  const city = await prisma.city.create({
    data: { slug: 'miami-dade', name: 'Miami-Dade', state: 'FL' },
  });

  console.log('driver journey');

  // 1. account + draft application, as AuthService.verifyOtp creates them
  const account = await prisma.account.create({
    data: {
      phone: '+13055551234',
      phoneVerifiedAt: new Date(),
      preregistration: { create: { status: 'draft', nextStep: 'personal_info' } },
      referralCode: { create: { code: 'ABC23456' } },
    },
    include: { preregistration: true },
  });
  check('account created with draft application', account.preregistration.status, 'draft');
  const preregId = account.preregistration.id;

  // 2–3. personal info, then vehicle
  await prisma.preregistration.update({
    where: { id: preregId },
    data: {
      firstName: 'Ada',
      lastName: 'Lovelace',
      cityId: city.id,
      completedSteps: { set: ['personal_info'] },
      nextStep: 'vehicle_info',
    },
  });
  await prisma.vehicle.create({
    data: { preregistrationId: preregId, make: 'Toyota', model: 'Camry', year: 2021 },
  });
  const withVehicle = await prisma.preregistration.update({
    where: { id: preregId },
    data: {
      completedSteps: { set: ['personal_info', 'vehicle_info'] },
      nextStep: 'documents',
    },
  });
  check('enum array persists both steps', withVehicle.completedSteps, [
    'personal_info',
    'vehicle_info',
  ]);

  // 4. documents
  for (const type of ['license', 'insurance', 'registration']) {
    await prisma.document.create({
      data: {
        preregistrationId: preregId,
        type,
        status: 'uploaded',
        storageKey: `preregistrations/${account.id}/${type}/x.jpg`,
        uploadedAt: new Date(),
      },
    });
  }
  check(
    'three documents uploaded',
    await prisma.document.count({ where: { preregistrationId: preregId } }),
    3,
  );

  let dupDoc = false;
  try {
    await prisma.document.create({
      data: { preregistrationId: preregId, type: 'license', status: 'uploaded' },
    });
  } catch {
    dupDoc = true;
  }
  check('a document type cannot be uploaded twice', dupDoc, true);

  // 5. submit — the raw sequence call PreregistrationService.submit() makes
  const [{ nextval }] = await prisma.$queryRaw`SELECT nextval('waitlist_number_seq')`;
  const submitted = await prisma.preregistration.update({
    where: { id: preregId },
    data: {
      status: 'submitted',
      nextStep: null,
      completedSteps: { set: ['personal_info', 'vehicle_info', 'documents', 'review'] },
      waitlistNumber: Number(nextval),
      submittedAt: new Date(),
    },
  });
  check('first driver receives waitlist #1', submitted.waitlistNumber, 1);
  check('status advanced to submitted', submitted.status, 'submitted');
  check('cursor cleared after submit', submitted.nextStep, null);

  // 6. a second driver must not collide
  const second = await prisma.account.create({
    data: { phone: '+13055559999', preregistration: { create: { status: 'draft' } } },
    include: { preregistration: true },
  });
  const [{ nextval: n2 }] = await prisma.$queryRaw`SELECT nextval('waitlist_number_seq')`;
  check('second driver receives waitlist #2', Number(n2), 2);

  let dupWaitlist = false;
  try {
    await prisma.preregistration.update({
      where: { id: second.preregistration.id },
      data: { waitlistNumber: 1 },
    });
  } catch {
    dupWaitlist = true;
  }
  check('waitlist numbers cannot be duplicated', dupWaitlist, true);

  // 7. referral redemption is one-per-invitee
  const code = await prisma.referralCode.findUnique({ where: { code: 'ABC23456' } });
  await prisma.referralRedemption.create({
    data: {
      referralCodeId: code.id,
      inviterAccountId: account.id,
      inviteeAccountId: second.id,
    },
  });
  let secondRedemption = false;
  try {
    await prisma.referralRedemption.create({
      data: {
        referralCodeId: code.id,
        inviterAccountId: account.id,
        inviteeAccountId: second.id,
      },
    });
  } catch {
    secondRedemption = true;
  }
  check('an invitee can only be referred once', secondRedemption, true);

  const summary = await prisma.referralCode.findUnique({
    where: { accountId: account.id },
    include: { _count: { select: { redemptions: true } } },
  });
  check('referral count reflects the redemption', summary._count.redemptions, 1);

  // 8. the admin list query, with filters and relation includes
  console.log('\nadmin queries');
  const listed = await prisma.preregistration.findMany({
    where: { account: { deletedAt: null }, status: 'submitted' },
    include: { city: true, vehicle: true, documents: true },
    orderBy: { createdAt: 'desc' },
  });
  check('list returns the submitted application', listed.length, 1);
  check('list joins the vehicle', listed[0].vehicle?.model, 'Camry');
  check('list joins the city', listed[0].city?.name, 'Miami-Dade');

  // search across name/email/phone, as AdminPreregistrationsService builds it
  const searched = await prisma.preregistration.findMany({
    where: {
      OR: [
        { firstName: { contains: 'ada', mode: 'insensitive' } },
        { lastName: { contains: 'ada', mode: 'insensitive' } },
        { waitlistNumber: 1 },
      ],
    },
  });
  check('case-insensitive search finds the driver', searched.length, 1);

  const grouped = await prisma.preregistration.groupBy({
    by: ['status'],
    _count: { _all: true },
  });
  check(
    'analytics groups by status',
    grouped.map((g) => `${g.status}:${g._count._all}`).sort(),
    ['draft:1', 'submitted:1'],
  );

  // the timeseries raw query behind the admin chart
  const ts = await prisma.$queryRaw`
    SELECT d::date AS day, COUNT(c.id)::int AS created
    FROM generate_series(CURRENT_DATE - 6, CURRENT_DATE, '1 day') AS d
    LEFT JOIN preregistrations c ON c."createdAt"::date = d::date
    GROUP BY d ORDER BY d ASC
  `;
  check('timeseries returns 7 zero-filled days', ts.length, 7);
  check(
    'timeseries counts today',
    ts[ts.length - 1].created,
    2,
  );

  // 9. deletion cascade — the purge job's core guarantee
  console.log('\naccount deletion');
  await prisma.account.delete({ where: { id: account.id } });
  check(
    'purge removes the application',
    await prisma.preregistration.count({ where: { id: preregId } }),
    0,
  );
  check(
    'purge removes the documents',
    await prisma.document.count({ where: { preregistrationId: preregId } }),
    0,
  );
  check(
    'purge removes the referral code',
    await prisma.referralCode.count({ where: { accountId: account.id } }),
    0,
  );
}

main()
  .catch((e) => {
    console.error('ERROR:', e.message);
    failures++;
  })
  .finally(async () => {
    await prisma.$disconnect();
    await pool.end().catch(() => undefined);
    console.log(`\n${failures === 0 ? 'PASS' : `FAIL — ${failures} check(s)`}`);
    process.exit(failures === 0 ? 0 : 1);
  });
