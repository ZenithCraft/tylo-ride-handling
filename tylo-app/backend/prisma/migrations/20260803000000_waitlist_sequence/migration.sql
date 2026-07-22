-- Waitlist positions come from a sequence rather than MAX(waitlist_number)+1.
--
-- Two drivers submitting in the same millisecond must not receive the same
-- position, and a position must never be reused after a deletion — a driver
-- who sees "#1,247" and later sees a different number stops trusting the app.
-- nextval() is atomic and non-transactional, which is exactly what is wanted:
-- a rolled-back submit burns a number rather than handing it to someone else.

CREATE SEQUENCE IF NOT EXISTS waitlist_number_seq
  AS INTEGER
  START WITH 1
  INCREMENT BY 1
  NO CYCLE;

-- If this runs against a database that already holds submissions, move the
-- sequence past the highest existing value.
--
-- is_called = false is deliberate: it makes the *next* nextval() return
-- exactly this number. With `true` the value is treated as already consumed,
-- so on an empty database the first driver would be handed #2 rather than #1.
SELECT setval(
  'waitlist_number_seq',
  COALESCE((SELECT MAX("waitlistNumber") FROM preregistrations), 0) + 1,
  false
);
