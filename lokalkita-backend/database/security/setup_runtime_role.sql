-- database/security/setup_runtime_role.sql
-- Manual/controlled SQL template for provisioning the least-privilege runtime role on PostgreSQL.
-- NEVER commit real passwords to Git. Replace <STRONG_RUNTIME_PASSWORD> only in your local SQL console.
--
-- After creating lokalkita_app, update DATABASE_URL in lokalkita-backend/.env to authenticate as lokalkita_app
-- (keep MIGRATION_DATABASE_URL separate for migrations).

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'lokalkita_app') THEN
    CREATE ROLE lokalkita_app
      LOGIN
      NOSUPERUSER
      NOCREATEDB
      NOCREATEROLE
      NOINHERIT
      NOREPLICATION
      NOBYPASSRLS
      PASSWORD '<STRONG_RUNTIME_PASSWORD>';
  END IF;
END
$$;

REVOKE CREATE ON SCHEMA public FROM lokalkita_app;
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
