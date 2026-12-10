-- ============================================================================
-- GazTakip - QR Kodlu Gaz Tüpü Takip ve Depo Yönetim Sistemi
-- Supabase PostgreSQL Veritabanı Şeması (Realtime + RLS + İndeksler + Görünümler)
-- ============================================================================

-- UUID ve kripto fonksiyonları için eklenti
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. PROFILES (Yönetici ve Saha / Depo Çalışanları)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  auth_user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL,
  full_name TEXT NOT NULL,
  username TEXT UNIQUE NOT NULL,
  email TEXT UNIQUE,
  role TEXT NOT NULL DEFAULT 'staff' CHECK (role IN ('admin', 'staff')),
  pin_code TEXT NOT NULL,
  vehicle_plate TEXT,
  phone TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.profiles IS 'Uygulama kullanıcıları (Yönetici ve Saha/Depo Çalışanları)';

-- ----------------------------------------------------------------------------
-- 2. GAS_TYPES (Gaz Türü Tanımları - Yönetici tarafından eklenebilir)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.gas_types (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT UNIQUE NOT NULL,
  code TEXT UNIQUE NOT NULL,
  color_hex TEXT NOT NULL DEFAULT '#1565C0',
  default_volumes INTEGER[] NOT NULL DEFAULT '{10,20,40,50}',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.gas_types IS 'Sistemde tanımlı endüstriyel gaz türleri';

-- ----------------------------------------------------------------------------
-- 3. CUSTOMERS (Müşteriler)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.customers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  tax_number TEXT,
  contact_person TEXT,
  phone TEXT,
  address TEXT,
  city TEXT,
  notes TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.customers IS 'Gaz tüpü teslimatı yapılan müşteri ve işletmeler';

-- ----------------------------------------------------------------------------
-- 4. CYLINDERS (Gaz Tüpleri - Ham QR Metni Benzersiz Anahtar)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.cylinders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  raw_qr_value TEXT UNIQUE NOT NULL,
  serial_number TEXT,
  gas_type TEXT NOT NULL,
  volume_liters INTEGER NOT NULL DEFAULT 50 CHECK (volume_liters > 0),
  status TEXT NOT NULL DEFAULT 'empty' CHECK (status IN ('full', 'empty', 'customer_custody')),
  location_type TEXT NOT NULL DEFAULT 'warehouse' CHECK (location_type IN ('warehouse', 'customer', 'vehicle')),
  customer_id UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  holder_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  last_updated_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  last_updated_by_name TEXT,
  last_transaction_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.cylinders IS 'Mevcut QR kodlu gaz tüpleri (raw_qr_value düz seri no veya URL olabilir)';
COMMENT ON COLUMN public.cylinders.raw_qr_value IS 'QR koddan okutulan birebir ham metin (UNIQUE)';

-- ----------------------------------------------------------------------------
-- 5. TRANSACTIONS (Tüm Okutma, Teslimat, İade ve Dolum Hareketleri)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  cylinder_id UUID NOT NULL REFERENCES public.cylinders(id) ON DELETE CASCADE,
  raw_qr_value TEXT NOT NULL,
  action_type TEXT NOT NULL CHECK (
    action_type IN (
      'register',
      'warehouse_in_full',
      'warehouse_in_empty',
      'customer_delivery',
      'customer_return_vehicle',
      'customer_return_warehouse',
      'refill_complete'
    )
  ),
  previous_status TEXT,
  new_status TEXT NOT NULL,
  previous_location TEXT,
  new_location TEXT NOT NULL,
  customer_id UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  customer_name TEXT,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  user_name TEXT NOT NULL,
  notes TEXT,
  batch_id TEXT,
  client_timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  synced_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.transactions IS 'Tüp bazlı tüm saha ve depo hareketlerinin değişmez denetim kaydı';

-- ----------------------------------------------------------------------------
-- İNDEKSLER (Yüksek hızlı QR arama ve raporlama)
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_cylinders_raw_qr ON public.cylinders (raw_qr_value);
CREATE INDEX IF NOT EXISTS idx_cylinders_status ON public.cylinders (status);
CREATE INDEX IF NOT EXISTS idx_cylinders_location ON public.cylinders (location_type);
CREATE INDEX IF NOT EXISTS idx_cylinders_gas_type ON public.cylinders (gas_type);
CREATE INDEX IF NOT EXISTS idx_cylinders_customer ON public.cylinders (customer_id);
CREATE INDEX IF NOT EXISTS idx_cylinders_holder ON public.cylinders (holder_user_id);

CREATE INDEX IF NOT EXISTS idx_transactions_cylinder_time ON public.transactions (cylinder_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_user_time ON public.transactions (user_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_customer_time ON public.transactions (customer_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_client_ts ON public.transactions (client_timestamp DESC);

-- ----------------------------------------------------------------------------
-- OTOMATİK UPDATED_AT TETİKLEYİCİSİ
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

DROP TRIGGER IF EXISTS trg_customers_updated_at ON public.customers;
CREATE TRIGGER trg_customers_updated_at
  BEFORE UPDATE ON public.customers
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

DROP TRIGGER IF EXISTS trg_cylinders_updated_at ON public.cylinders;
CREATE TRIGGER trg_cylinders_updated_at
  BEFORE UPDATE ON public.cylinders
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- ----------------------------------------------------------------------------
-- RAPORLAMA GÖRÜNÜMLERİ (Canlı Depo Özeti & Personel Günlük İstatistikleri)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.v_warehouse_stock_summary AS
SELECT
  gas_type,
  COUNT(*) FILTER (WHERE location_type = 'warehouse' AND status = 'full') AS warehouse_full_count,
  COUNT(*) FILTER (WHERE location_type = 'warehouse' AND status = 'empty') AS warehouse_empty_count,
  COUNT(*) FILTER (WHERE location_type = 'vehicle') AS vehicle_empty_count,
  COUNT(*) FILTER (WHERE status = 'customer_custody') AS customer_custody_count,
  COUNT(*) AS total_count
FROM public.cylinders
GROUP BY gas_type
ORDER BY gas_type;

CREATE OR REPLACE VIEW public.v_daily_employee_stats AS
SELECT
  DATE(client_timestamp AT TIME ZONE 'Europe/Istanbul') AS work_date,
  user_id,
  user_name,
  COUNT(*) AS total_operations,
  COUNT(*) FILTER (WHERE action_type = 'customer_delivery') AS deliveries,
  COUNT(*) FILTER (WHERE action_type IN ('customer_return_vehicle', 'customer_return_warehouse')) AS returns,
  COUNT(*) FILTER (WHERE action_type IN ('warehouse_in_full', 'warehouse_in_empty')) AS warehouse_entries,
  COUNT(*) FILTER (WHERE action_type = 'refill_complete') AS refills
FROM public.transactions
GROUP BY work_date, user_id, user_name
ORDER BY work_date DESC, total_operations DESC;

-- ----------------------------------------------------------------------------
-- REALTIME YAYINLARI (Anlık Depo & Saha Senkronizasyonu)
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND tablename = 'cylinders'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.cylinders;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND tablename = 'customers'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.customers;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND tablename = 'transactions'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.transactions;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND tablename = 'gas_types'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.gas_types;
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- ROW LEVEL SECURITY (RLS) POLİTİKALARI
-- Not: Üretim ortamında Supabase Auth zorunlu kılındığında 'USING (auth.uid() IS NOT NULL)'
-- politikalarına geçiş yapınız. Saha PIN girişi ile hızlı başlangıç için aktif politikalar
-- anon ve authenticated rollere izin verecek şekilde yapılandırılmıştır.
-- ----------------------------------------------------------------------------
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gas_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cylinders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "profiles_select_all" ON public.profiles;
CREATE POLICY "profiles_select_all" ON public.profiles FOR SELECT USING (TRUE);
DROP POLICY IF EXISTS "profiles_upsert_all" ON public.profiles;
CREATE POLICY "profiles_upsert_all" ON public.profiles FOR ALL USING (TRUE) WITH CHECK (TRUE);

DROP POLICY IF EXISTS "gas_types_all" ON public.gas_types;
CREATE POLICY "gas_types_all" ON public.gas_types FOR ALL USING (TRUE) WITH CHECK (TRUE);

DROP POLICY IF EXISTS "customers_all" ON public.customers;
CREATE POLICY "customers_all" ON public.customers FOR ALL USING (TRUE) WITH CHECK (TRUE);

DROP POLICY IF EXISTS "cylinders_all" ON public.cylinders;
CREATE POLICY "cylinders_all" ON public.cylinders FOR ALL USING (TRUE) WITH CHECK (TRUE);

DROP POLICY IF EXISTS "transactions_all" ON public.transactions;
CREATE POLICY "transactions_all" ON public.transactions FOR ALL USING (TRUE) WITH CHECK (TRUE);
