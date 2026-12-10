-- ============================================================================
-- Migration 0003: Dolu/Boş Verilen & Dolu/Boş Alınan işlem türleri desteği
-- ============================================================================

DROP VIEW IF EXISTS v_daily_employee_stats;

CREATE TABLE transactions_new (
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

INSERT INTO transactions_new SELECT * FROM transactions;
DROP TABLE transactions;
ALTER TABLE transactions_new RENAME TO transactions;

CREATE INDEX IF NOT EXISTS idx_transactions_cylinder_time ON transactions(cylinder_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_user_time ON transactions(user_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_customer_time ON transactions(customer_id, client_timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_client_ts ON transactions(client_timestamp DESC);

CREATE VIEW v_daily_employee_stats AS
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
