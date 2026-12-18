-- 007_security_grants_and_api_hardening.sql
-- Defense-in-depth hardening:
-- 1. Revokes direct table privileges from PUBLIC, anon, and authenticated roles.
-- 2. Enables Row Level Security (RLS) on core tables with ZERO policies for anon/authenticated.
-- 3. Grants least-privilege DML (SELECT, INSERT, UPDATE only) to lokalkita_app if that role exists.
-- Note: Disabling Supabase Data API in dashboard remains the primary isolation layer.

REVOKE ALL ON TABLE public.users FROM PUBLIC;
REVOKE ALL ON TABLE public.umkm FROM PUBLIC;
REVOKE ALL ON TABLE public.categories FROM PUBLIC;
REVOKE ALL ON TABLE public.products FROM PUBLIC;
REVOKE ALL ON TABLE public.schema_migrations FROM PUBLIC;

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.umkm ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.schema_migrations ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
    REVOKE ALL ON TABLE public.users, public.umkm, public.categories, public.products, public.schema_migrations FROM anon;
  END IF;

  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
    REVOKE ALL ON TABLE public.users, public.umkm, public.categories, public.products, public.schema_migrations FROM authenticated;
  END IF;

  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'lokalkita_app') THEN
    GRANT USAGE ON SCHEMA public TO lokalkita_app;
    REVOKE ALL ON TABLE public.schema_migrations FROM lokalkita_app;
    REVOKE ALL ON TABLE public.users, public.umkm, public.categories, public.products FROM lokalkita_app;
    GRANT SELECT, INSERT, UPDATE ON TABLE public.users, public.umkm, public.categories, public.products TO lokalkita_app;

    DROP POLICY IF EXISTS lokalkita_app_users_access ON public.users;
    CREATE POLICY lokalkita_app_users_access ON public.users
      FOR ALL TO lokalkita_app USING (TRUE) WITH CHECK (TRUE);

    DROP POLICY IF EXISTS lokalkita_app_umkm_access ON public.umkm;
    CREATE POLICY lokalkita_app_umkm_access ON public.umkm
      FOR ALL TO lokalkita_app USING (TRUE) WITH CHECK (TRUE);

    DROP POLICY IF EXISTS lokalkita_app_categories_access ON public.categories;
    CREATE POLICY lokalkita_app_categories_access ON public.categories
      FOR ALL TO lokalkita_app USING (TRUE) WITH CHECK (TRUE);

    DROP POLICY IF EXISTS lokalkita_app_products_access ON public.products;
    CREATE POLICY lokalkita_app_products_access ON public.products
      FOR ALL TO lokalkita_app USING (TRUE) WITH CHECK (TRUE);
  ELSE
    RAISE NOTICE 'Role lokalkita_app not found yet. Run database/security/setup_runtime_role.sql (with a secure password) and re-grant privileges when ready.';
  END IF;
END
$$;
