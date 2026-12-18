-- 006_optional_search_trgm_indexes.sql
-- Conditionally creates GIN trigram indexes for case-insensitive substring search
-- on products.name and umkm.name if pg_trgm is available on the PostgreSQL instance.

DO $$
DECLARE
  opclass_schema TEXT;
BEGIN
  BEGIN
    CREATE EXTENSION IF NOT EXISTS pg_trgm;
  EXCEPTION
    WHEN insufficient_privilege OR undefined_file THEN
      RAISE NOTICE 'pg_trgm extension could not be enabled automatically; checking existing installation.';
  END;

  SELECT n.nspname
    INTO opclass_schema
  FROM pg_opclass oc
  JOIN pg_namespace n ON n.oid = oc.opcnamespace
  WHERE oc.opcname = 'gin_trgm_ops'
  LIMIT 1;

  IF opclass_schema IS NULL THEN
    RAISE NOTICE 'gin_trgm_ops not available; skipping optional trigram indexes.';
  ELSE
    EXECUTE format(
      'CREATE INDEX IF NOT EXISTS idx_products_name_trgm ON public.products USING GIN (lower(name) %I.gin_trgm_ops)',
      opclass_schema
    );
    EXECUTE format(
      'CREATE INDEX IF NOT EXISTS idx_umkm_name_trgm ON public.umkm USING GIN (lower(name) %I.gin_trgm_ops)',
      opclass_schema
    );
  END IF;
END
$$;
