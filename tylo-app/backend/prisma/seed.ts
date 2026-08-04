/**
 * Development seed.
 *
 * Cities are real (launch market per SOW v3 §3). Everything else is synthetic:
 * SOW §11 forbids production data in development or staging under any
 * circumstances, so this file must never grow a real-data import.
 */
import { AdminRole, PrismaClient } from '@prisma/client';
import * as argon2 from 'argon2';

const prisma = new PrismaClient();

const CITIES = [
  // driverGoal drives the progress figure on the waitlist screen. No launch
  // date yet — the app shows "we will notify you" until one is set.
  { slug: 'miami-dade', name: 'Miami-Dade', state: 'FL', driverGoal: 1000 },
  { slug: 'broward', name: 'Broward', state: 'FL', driverGoal: 500 },
];

async function main() {
  if (process.env.NODE_ENV === 'production') {
    throw new Error('refusing to seed a production database');
  }

  for (const city of CITIES) {
    await prisma.city.upsert({
      where: { slug: city.slug },
      create: { ...city, timezone: 'America/New_York', active: true },
      update: {
        name: city.name,
        state: city.state,
        driverGoal: city.driverGoal,
        active: true,
      },
    });
  }
  console.log(`✓ ${CITIES.length} cities`);

  const email = process.env.SEED_ADMIN_EMAIL ?? 'admin@tylo.local';
  const password = process.env.SEED_ADMIN_PASSWORD ?? 'ChangeMe!2026';

  await prisma.adminUser.upsert({
    where: { email },
    create: {
      email,
      name: 'TYLO Admin',
      role: AdminRole.owner,
      passwordHash: await argon2.hash(password, { type: argon2.argon2id }),
    },
    update: {},
  });
  console.log(`✓ admin ${email} / ${password}`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
