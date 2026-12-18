-- 005_create_products_table.sql
-- UMKM product catalog with exact INTEGER Rupiah price, unit, 4 availability statuses,
-- and strict separation between updated_at and availability_updated_at.

CREATE TABLE IF NOT EXISTS public.products (
  id UUID NOT NULL DEFAULT gen_random_uuid(),
  umkm_id UUID NOT NULL,
  category_id UUID NOT NULL,
  name VARCHAR(160) NOT NULL,
  description TEXT NOT NULL,
  price INTEGER NOT NULL,
  unit VARCHAR(30) NOT NULL DEFAULT 'pcs',
  image_url TEXT NULL,
  availability_status VARCHAR(20) NOT NULL DEFAULT 'READY_STOCK',
  availability_updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT pk_products PRIMARY KEY (id),
  CONSTRAINT fk_products_umkm FOREIGN KEY (umkm_id)
    REFERENCES public.umkm (id)
    ON DELETE RESTRICT
    ON UPDATE RESTRICT,
  CONSTRAINT fk_products_category FOREIGN KEY (category_id)
    REFERENCES public.categories (id)
    ON DELETE RESTRICT
    ON UPDATE RESTRICT,
  CONSTRAINT chk_products_name_length CHECK (char_length(btrim(name)) >= 2),
  CONSTRAINT chk_products_description_nonempty CHECK (char_length(btrim(description)) > 0),
  CONSTRAINT chk_products_price_range CHECK (price > 0 AND price <= 100000000),
  CONSTRAINT chk_products_unit_nonempty CHECK (char_length(btrim(unit)) >= 1),
  CONSTRAINT chk_products_image_url_http CHECK (
    image_url IS NULL OR image_url ~ '^https?://'
  ),
  CONSTRAINT chk_products_availability_status CHECK (
    availability_status IN ('READY_STOCK', 'LIMITED_STOCK', 'PRE_ORDER', 'OUT_OF_STOCK')
  )
);

CREATE INDEX IF NOT EXISTS idx_products_umkm_active
  ON public.products (umkm_id, is_active);

CREATE INDEX IF NOT EXISTS idx_products_category_active
  ON public.products (category_id, is_active);

CREATE INDEX IF NOT EXISTS idx_products_active_created
  ON public.products (created_at DESC)
  WHERE is_active = TRUE;

CREATE OR REPLACE FUNCTION public.sync_product_availability_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.availability_status IS DISTINCT FROM OLD.availability_status THEN
    NEW.availability_updated_at = NOW();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_products_set_updated_at ON public.products;
CREATE TRIGGER trg_products_set_updated_at
  BEFORE UPDATE ON public.products
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_products_sync_availability_timestamp ON public.products;
CREATE TRIGGER trg_products_sync_availability_timestamp
  BEFORE UPDATE ON public.products
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_product_availability_timestamp();
