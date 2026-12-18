-- 002_create_users_table.sql
-- Authenticated accounts with strictly two technical roles: CUSTOMER and ADMIN.

CREATE TABLE IF NOT EXISTS public.users (
  id UUID NOT NULL DEFAULT gen_random_uuid(),
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(255) NOT NULL,
  password_hash TEXT NOT NULL,
  role VARCHAR(20) NOT NULL DEFAULT 'CUSTOMER',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT pk_users PRIMARY KEY (id),
  CONSTRAINT uq_users_email UNIQUE (email),
  CONSTRAINT chk_users_full_name_length CHECK (char_length(btrim(full_name)) >= 2),
  CONSTRAINT chk_users_email_normalized CHECK (email = lower(btrim(email)) AND email <> ''),
  CONSTRAINT chk_users_password_hash_length CHECK (char_length(password_hash) >= 50),
  CONSTRAINT chk_users_role CHECK (role IN ('CUSTOMER', 'ADMIN'))
);

DROP TRIGGER IF EXISTS trg_users_set_updated_at ON public.users;
CREATE TRIGGER trg_users_set_updated_at
  BEFORE UPDATE ON public.users
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();
