-- 001_create_migration_helpers.sql
-- Shared trigger function to keep updated_at current on row updates.
-- Intentionally does NOT modify products.availability_updated_at.

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;
