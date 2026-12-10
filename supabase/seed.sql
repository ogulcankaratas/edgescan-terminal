-- ============================================================================
-- GazTakip - Örnek Test Verileri (Seed Data)
-- Önce supabase/schema.sql dosyasını çalıştırın, ardından bu dosyayı uygulayın.
-- ============================================================================

-- 1. Personel Profilleri (1 Yönetici + 3 Saha/Depo Çalışanı)
INSERT INTO public.profiles (id, full_name, username, email, role, pin_code, vehicle_plate, phone)
VALUES
  ('11111111-1111-1111-1111-111111111101', 'Ahmet Yılmaz', 'admin', 'ahmet@gaztakip.com', 'admin', '1234', NULL, '0532 100 00 01'),
  ('11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', 'mehmet', 'mehmet@gaztakip.com', 'staff', '1111', '34 GAZ 102', '0532 100 00 02'),
  ('11111111-1111-1111-1111-111111111103', 'Mustafa Demir', 'mustafa', 'mustafa@gaztakip.com', 'staff', '2222', '34 GAZ 103', '0532 100 00 03'),
  ('11111111-1111-1111-1111-111111111104', 'Ali Çelik', 'ali', 'ali@gaztakip.com', 'staff', '3333', '34 GAZ 104', '0532 100 00 04')
ON CONFLICT (username) DO NOTHING;

-- 2. Gaz Türleri
INSERT INTO public.gas_types (name, code, color_hex, default_volumes)
VALUES
  ('Oksijen', 'O2', '#1565C0', '{10,20,40,50}'),
  ('Azot', 'N2', '#2E7D32', '{10,40,50}'),
  ('Argon', 'Ar', '#00838F', '{10,40,50}'),
  ('CO2', 'CO2', '#455A64', '{10,20,40,50}'),
  ('Asetilen', 'C2H2', '#C62828', '{10,40}'),
  ('LPG', 'LPG', '#EF6C00', '{12,24,45}')
ON CONFLICT (name) DO NOTHING;

-- 3. Müşteriler
INSERT INTO public.customers (id, name, tax_number, contact_person, phone, address, city, created_by)
VALUES
  ('22222222-2222-2222-2222-222222222201', 'Anadolu Metal Sanayi A.Ş.', '1234567890', 'Hakan Arslan', '0216 444 10 01', 'İMES Sanayi Sitesi C Blok No:14 Ümraniye', 'İstanbul', '11111111-1111-1111-1111-111111111101'),
  ('22222222-2222-2222-2222-222222222202', 'Marmara Kaynak ve Çelik Ltd.', '2345678901', 'Serkan Yıldız', '0262 658 20 02', 'GOSB İhsan Dede Cad. No:42 Gebze', 'Kocaeli', '11111111-1111-1111-1111-111111111101'),
  ('22222222-2222-2222-2222-222222222203', 'Özel Şifa Hastanesi', '3456789012', 'Dr. Selin Öztürk', '0212 333 30 03', 'Bağdat Cad. No:215 Kadıköy', 'İstanbul', '11111111-1111-1111-1111-111111111101'),
  ('22222222-2222-2222-2222-222222222204', 'Kuzey Gıda Soğutma San. Tic.', '4567890123', 'Murat Şahin', '0216 590 40 04', 'Tuzla Deri OSB 5. Yol No:8', 'İstanbul', '11111111-1111-1111-1111-111111111101')
ON CONFLICT (id) DO NOTHING;

-- 4. Örnek Gaz Tüpleri (Hem düz seri numarası hem de URL formatlı mevcut QR kodlar!)
INSERT INTO public.cylinders (
  id, raw_qr_value, serial_number, gas_type, volume_liters,
  status, location_type, customer_id, holder_user_id,
  last_updated_by, last_updated_by_name, last_transaction_at
)
VALUES
  -- Depoda Dolu Tüpler
  ('33333333-3333-3333-3333-333333333301', 'OX-2025-00101', 'OX-2025-00101', 'Oksijen', 50, 'full', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', NOW() - INTERVAL '3 hours'),
  ('33333333-3333-3333-3333-333333333302', 'https://gaz.firma.com/t/OX-2025-00102', 'OX-2025-00102', 'Oksijen', 50, 'full', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', NOW() - INTERVAL '2 hours'),
  ('33333333-3333-3333-3333-333333333303', 'AR-2025-00201', 'AR-2025-00201', 'Argon', 50, 'full', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111103', 'Mustafa Demir', NOW() - INTERVAL '4 hours'),
  ('33333333-3333-3333-3333-333333333304', 'https://qr.endustrigaz.tr/id=CO2-40-00301', 'CO2-40-00301', 'CO2', 40, 'full', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111103', 'Mustafa Demir', NOW() - INTERVAL '1 hour'),
  ('33333333-3333-3333-3333-333333333305', 'AZ-2025-00401', 'AZ-2025-00401', 'Azot', 50, 'full', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111101', 'Ahmet Yılmaz', NOW() - INTERVAL '5 hours'),
  ('33333333-3333-3333-3333-333333333306', 'AS-2025-00501', 'AS-2025-00501', 'Asetilen', 40, 'full', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111104', 'Ali Çelik', NOW() - INTERVAL '2 hours'),

  -- Depoda Boş Tüpler (Dolum Bekleyen)
  ('33333333-3333-3333-3333-333333333307', 'OX-2025-00103', 'OX-2025-00103', 'Oksijen', 50, 'empty', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', NOW() - INTERVAL '90 minutes'),
  ('33333333-3333-3333-3333-333333333308', 'AR-2025-00202', 'AR-2025-00202', 'Argon', 50, 'empty', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111103', 'Mustafa Demir', NOW() - INTERVAL '45 minutes'),
  ('33333333-3333-3333-3333-333333333309', 'LPG-2025-00601', 'LPG-2025-00601', 'LPG', 45, 'empty', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111104', 'Ali Çelik', NOW() - INTERVAL '30 minutes'),

  -- Müşteride Zimmetli Tüpler
  ('33333333-3333-3333-3333-333333333310', 'https://gaz.firma.com/t/OX-2025-00104', 'OX-2025-00104', 'Oksijen', 50, 'customer_custody', 'customer', '22222222-2222-2222-2222-222222222203', NULL, '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', NOW() - INTERVAL '6 hours'),
  ('33333333-3333-3333-3333-333333333311', 'AR-2025-00203', 'AR-2025-00203', 'Argon', 50, 'customer_custody', 'customer', '22222222-2222-2222-2222-222222222201', NULL, '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', NOW() - INTERVAL '5 hours'),
  ('33333333-3333-3333-3333-333333333312', 'AS-2025-00502', 'AS-2025-00502', 'Asetilen', 40, 'customer_custody', 'customer', '22222222-2222-2222-2222-222222222202', NULL, '11111111-1111-1111-1111-111111111103', 'Mustafa Demir', NOW() - INTERVAL '4 hours'),
  ('33333333-3333-3333-3333-333333333313', 'CO2-2025-00302', 'CO2-2025-00302', 'CO2', 50, 'customer_custody', 'customer', '22222222-2222-2222-2222-222222222204', NULL, '11111111-1111-1111-1111-111111111104', 'Ali Çelik', NOW() - INTERVAL '2 hours'),

  -- Çalışan Aracında Boş İade Alınan Tüp
  ('33333333-3333-3333-3333-333333333314', 'OX-2025-00105', 'OX-2025-00105', 'Oksijen', 10, 'empty', 'vehicle', NULL, '11111111-1111-1111-1111-111111111102', '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', NOW() - INTERVAL '20 minutes')
ON CONFLICT (raw_qr_value) DO NOTHING;

-- 5. Örnek İşlem Hareketleri
INSERT INTO public.transactions (
  id, cylinder_id, raw_qr_value, action_type,
  previous_status, new_status, previous_location, new_location,
  customer_id, customer_name, user_id, user_name, notes, client_timestamp
)
VALUES
  ('44444444-4444-4444-4444-444444444401', '33333333-3333-3333-3333-333333333301', 'OX-2025-00101', 'refill_complete', 'empty', 'full', 'warehouse', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', 'Dolum hattı #1 tamamlandı', NOW() - INTERVAL '3 hours'),
  ('44444444-4444-4444-4444-444444444402', '33333333-3333-3333-3333-333333333310', 'https://gaz.firma.com/t/OX-2025-00104', 'customer_delivery', 'full', 'customer_custody', 'warehouse', 'customer', '22222222-2222-2222-2222-222222222203', 'Özel Şifa Hastanesi', '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', 'Acil medikal oksijen sevkiyatı', NOW() - INTERVAL '6 hours'),
  ('44444444-4444-4444-4444-444444444403', '33333333-3333-3333-3333-333333333311', 'AR-2025-00203', 'customer_delivery', 'full', 'customer_custody', 'warehouse', 'customer', '22222222-2222-2222-2222-222222222201', 'Anadolu Metal Sanayi A.Ş.', '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', 'Kaynak atölyesi teslimatı', NOW() - INTERVAL '5 hours'),
  ('44444444-4444-4444-4444-444444444404', '33333333-3333-3333-3333-333333333312', 'AS-2025-00502', 'customer_delivery', 'full', 'customer_custody', 'warehouse', 'customer', '22222222-2222-2222-2222-222222222202', 'Marmara Kaynak ve Çelik Ltd.', '11111111-1111-1111-1111-111111111103', 'Mustafa Demir', 'Gebze sevkiyatı', NOW() - INTERVAL '4 hours'),
  ('44444444-4444-4444-4444-444444444405', '33333333-3333-3333-3333-333333333307', 'OX-2025-00103', 'warehouse_in_empty', 'empty', 'empty', 'vehicle', 'warehouse', NULL, NULL, '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', 'Sahadan boş dönüş depoya alındı', NOW() - INTERVAL '90 minutes'),
  ('44444444-4444-4444-4444-444444444406', '33333333-3333-3333-3333-333333333314', 'OX-2025-00105', 'customer_return_vehicle', 'customer_custody', 'empty', 'customer', 'vehicle', '22222222-2222-2222-2222-222222222203', 'Özel Şifa Hastanesi', '11111111-1111-1111-1111-111111111102', 'Mehmet Kaya', 'Müşteriden boş iade araca yüklendi', NOW() - INTERVAL '20 minutes')
ON CONFLICT (id) DO NOTHING;
