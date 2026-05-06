-- Cleanup orphaned staging.batch_* tables
DO $$
DECLARE r RECORD; dropped INT := 0;
BEGIN
  FOR r IN SELECT tablename FROM pg_tables WHERE schemaname = 'staging'
  LOOP
    EXECUTE 'DROP TABLE IF EXISTS staging.' || quote_ident(r.tablename) || ' CASCADE';
    dropped := dropped + 1;
  END LOOP;
  RAISE NOTICE 'Dropped % staging tables', dropped;
END $$;
