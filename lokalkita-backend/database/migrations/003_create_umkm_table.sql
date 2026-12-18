-- 003_create_umkm_table.sql
-- External UMKM merchant profiles managed centrally by ADMIN.
-- Applies Phase 1B E.164 WhatsApp correction: ^62[0-9]{8,13}$ (10..15 total digits).

CREATE TABLE IF NOT EXISTS public.umkm (
  id UUID NOT NULL DEFAULT gen_random_uuid(),
  name VARCHAR(150) NOT NULL,
  initials VARCHAR(4) NULL,
  story TEXT NOT NULL,
  district VARCHAR(60) NOT NULL,
  address TEXT NOT NULL,
  whatsapp_number VARCHAR(15) NOT NULL,
  logo_url TEXT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT pk_umkm PRIMARY KEY (id),
  CONSTRAINT chk_umkm_name_length CHECK (char_length(btrim(name)) >= 2),
  CONSTRAINT chk_umkm_initials_length CHECK (
    initials IS NULL OR char_length(btrim(initials)) BETWEEN 1 AND 4
  ),
  CONSTRAINT chk_umkm_story_nonempty CHECK (char_length(btrim(story)) > 0),
  CONSTRAINT chk_umkm_district_padang CHECK (
    district IN (
      'Bungus Teluk Kabung',
      'Koto Tangah',
      'Kuranji',
      'Lubuk Begalung',
      'Lubuk Kilangan',
      'Nanggalo',
      'Padang Barat',
      'Padang Selatan',
      'Padang Timur',
      'Padang Utara',
      'Pauh'
    )
  ),
  CONSTRAINT chk_umkm_address_length CHECK (char_length(btrim(address)) >= 5),
  CONSTRAINT chk_umkm_whatsapp_e164 CHECK (whatsapp_number ~ '^62[0-9]{8,13}$'),
  CONSTRAINT chk_umkm_logo_url_http CHECK (
    logo_url IS NULL OR logo_url ~ '^https?://'
  )
);

CREATE INDEX IF NOT EXISTS idx_umkm_active_district
  ON public.umkm (district)
  WHERE is_active = TRUE;

DROP TRIGGER IF EXISTS trg_umkm_set_updated_at ON public.umkm;
CREATE TRIGGER trg_umkm_set_updated_at
  BEFORE UPDATE ON public.umkm
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();
