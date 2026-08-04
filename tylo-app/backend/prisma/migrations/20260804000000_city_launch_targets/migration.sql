-- Launch information per city.
--
-- Both nullable on purpose. Before a date is announced the app shows
-- "we will notify you" rather than a countdown to nothing, and without a
-- driver goal it hides the progress figure instead of showing progress
-- toward zero.

ALTER TABLE "cities" ADD COLUMN "launchDate" TIMESTAMP(3);
ALTER TABLE "cities" ADD COLUMN "driverGoal" INTEGER;
