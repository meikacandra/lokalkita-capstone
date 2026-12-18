-- 004_create_categories_table.sql
-- Reference product categories with case-insensitive uniqueness.

CREATE TABLE IF NOT EXISTS public.categories (
  id UUID NOT NULL DEFAULT gen_random_uuid(),
  name VARCHAR(80) NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT pk_categories PRIMARY KEY (id),
  CONSTRAINT chk_categories_name_length CHECK (char_length(btrim(name)) >= 2)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_categories_name_lower
  ON public.categories (lower(btrim(name)));

DROP TRIGGER IF EXISTS trg_categories_set_updated_at ON public.categories;
CREATE TRIGGER trg_categories_set_updated_at
  BEFORE UPDATE ON public.categories
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();
