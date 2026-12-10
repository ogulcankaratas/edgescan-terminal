-- ============================================================================
-- GazTakip - Cloudflare D1 (SQLite) Veritabanı Şeması
-- ============================================================================

PRAGMA foreign_keys = ON;

-- 1. PROFILES (Yönetici ve Saha / Depo Çalışanları)
CREATE TABLE IF NOT EXISTS profiles (
  id TEXT PRIMARY KEY,
  full_name TEXT NOT NULL,
  username TEXT NOT NULL UNIQUE,
  email TEXT UNIQUE,
  role TEXT NOT NULL DEFAULT 'staff' CHECK (role IN ('admin', 'staff')),
  pin_code TEXT NOT NULL,
  vehicle_plate TEXT,
  phone TEXT,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- 2. GAS_TYPES (Gaz Türü Tanımları)
CREATE TABLE IF NOT EXISTS gas_types (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  code TEXT NOT NULL UNIQUE,
  color_hex TEXT NOT NULL DEFAULT '#1565C0',
  default_volumes TEXT NOT NULL DEFAULT '[10,20,40,50]',
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- 3. CUSTOMERS (Müşteriler)
CREATE TABLE IF NOT EXISTS customers (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  tax_number TEXT,
  contact_person TEXT,
  phone TEXT,
  address TEXT,
  city TEXT,
  notes TEXT,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_by TEXT REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- 4. CYLINDERS (Gaz Tüpleri - raw_qr_value benzersiz ham QR kimliği)
CREATE TABLE IF NOT EXISTS cylinders (
  id TEXT PRIMARY KEY,
  raw_qr_value TEXT NOT NULL UNIQUE,
  serial_number TEXT,
  gas_type TEXT NOT NULL,
  volume_liters INTEGER NOT NULL DEFAULT 50 CHECK (volume_liters > 0),
  status TEXT NOT NULL DEFAULT 'empty' CHECK (status IN ('full', 'empty', 'customer_custody')),
  location_type TEXT NOT NULL DEFAULT 'warehouse' CHECK (location_type IN ('warehouse', 'customer', 'vehicle')),
  customer_id TEXT REFERENCES customers(id) ON DELETE SET NULL,
  holder_user_id TEXT REFERENCES profiles(id) ON DELETE SET NULL,
  last_updated_by TEXT REFERENCES profiles(id) ON DELETE SET NULL,
  last_updated_by_name TEXT,
  last_transaction_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- 5. TRANSACTIONS (Tüm Okutma, Teslimat, İade ve Dolum Hareketleri)
CREATE TABLE IF NOT EXISTS transactions (
  id TEXT PRIMARY KEY,
  cylinder_id TEXT NOT NULL REFERENCES cylinders(id) ON DELETE CASCADE,
  raw_qr_value TEXT NOT NULL,
  action_type TEXT NOT NULL CHECK (
    action_type IN (
      'register',
      'warehouse_in_full',
      'warehouse_in_empty',
      'customer_delivery',
      'customer_delivery_empty',
      'customer_return_vehicle',
      'customer_return_warehouse',
      'customer_return_full_vehicle',
      'customer_return_full_warehouse',
      'refill_complete'
    )
  ),
  previous_status TEXT,
  new_status TEXT NOT NULL,
  previous_location TEXT,
  new_location TEXT NOT NULL,
  customer_id TEXT REFERENCES customers(id) ON DELETE SET NULL,
  customer_name TEXT,
  user_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
  user_name TEXT NOT NULL,
  notes TEXT,
  batch_id TEXT,
  client_timestamp TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  synced_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- İNDEKSLER
CREATE INDEX IF NOT EXISTS idx_cylinders_raw_qr ON cylinders(raw_qr_value);
CREATE INDEX IF NOT EXISTS idx_cylinders_status ON cylinders(status);
CREATE INDEX IF NOT EXISTS idx_cylinders_location ON cylinders(location_type);
CREATE INDEX IF NOT EXISTS idx_cylinders_gas_type ON cylinders(gas_type);
CREATE INDEX IF NOT EXISTS idx_cylinders_customer ON cylinders(customer_id);
CREATE INDEX IF NOT EXISTS idx_cylinders_holder ON cylinders(holder_user_id);

CREATE INDEX IF NOT EXISTS idx_transactions_cylinder_time ON transactions(cylinder_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_user_time ON transactions(user_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_customer_time ON transactions(customer_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_client_ts ON transactions(client_timestamp DESC);

-- RAPORLAMA GÖRÜNÜMLERİ
CREATE VIEW IF NOT EXISTS v_warehouse_stock_summary AS
SELECT
  gas_type,
  SUM(CASE WHEN location_type = 'warehouse' AND status = 'full' THEN 1 ELSE 0 END) AS warehouse_full_count,
  SUM(CASE WHEN location_type = 'warehouse' AND status = 'empty' THEN 1 ELSE 0 END) AS warehouse_empty_count,
  SUM(CASE WHEN location_type = 'vehicle' THEN 1 ELSE 0 END) AS vehicle_empty_count,
  SUM(CASE WHEN status = 'customer_custody' THEN 1 ELSE 0 END) AS customer_custody_count,
  COUNT(*) AS total_count
FROM cylinders
GROUP BY gas_type
ORDER BY gas_type;

CREATE VIEW IF NOT EXISTS v_daily_employee_stats AS
SELECT
  substr(client_timestamp, 1, 10) AS work_date,
  user_id,
  user_name,
  COUNT(*) AS total_operations,
  SUM(CASE WHEN action_type IN ('customer_delivery', 'customer_delivery_empty') THEN 1 ELSE 0 END) AS deliveries,
  SUM(CASE WHEN action_type IN ('customer_return_vehicle', 'customer_return_warehouse', 'customer_return_full_vehicle', 'customer_return_full_warehouse') THEN 1 ELSE 0 END) AS returns,
  SUM(CASE WHEN action_type IN ('warehouse_in_full', 'warehouse_in_empty') THEN 1 ELSE 0 END) AS warehouse_entries,
  SUM(CASE WHEN action_type = 'refill_complete' THEN 1 ELSE 0 END) AS refills
FROM transactions
GROUP BY work_date, user_id, user_name
ORDER BY work_date DESC, total_operations DESC;
