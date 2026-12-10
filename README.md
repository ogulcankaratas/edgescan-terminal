# GazTakip — QR Kodlu Gaz Tüpü Takip ve Depo Yönetim Mobil Uygulaması

Gaz dolum ve dağıtım şirketleri için el terminallerinin yerini alan, çalışanların kendi **Android** ve **iOS** telefonlarına kurabileceği, çevrimdışı destekli (offline-first) ve **Cloudflare Workers + D1 + Durable Objects** altyapılı Flutter mobil uygulaması.

## Mimari (Cloudflare Edge + Offline-First Hive)

- **Veritabanı — Cloudflare D1 (`gaz-takip-terminal-db`, EEUR):** `profiles`, `gas_types`, `customers`, `cylinders` (`raw_qr_value UNIQUE`), `transactions` tabloları, indeksler ve raporlama görünümleri ([0001_schema.sql](cloudflare-backend/migrations/0001_schema.sql), [0002_seed.sql](cloudflare-backend/migrations/0002_seed.sql)).
- **API & Yetkilendirme — Cloudflare Workers (`gaz-takip-api`):** `https://gaz-takip-api.ogulcankaratas185.workers.dev` adresinde canlı. Web Crypto HMAC-SHA256 oturum doğrulaması (`AUTH_SECRET` Worker Secret), toplu senkronizasyon (`/api/sync/push`, `/api/sync/pull`) ve yapılandırılmış JSON log/trace gözlemlenebilirliği ([worker.mjs](cloudflare-backend/src/worker.mjs)).
- **Anlık Senkronizasyon — Cloudflare Durable Objects (`SyncHub`):** Hibernatable WebSocket API (`/api/realtime`) ile bir çalışan sahada okutma yaptığında diğer tüm telefonlara anında güncelleme bildirimi gönderilir.
- **Çevrimdışı (Offline) Çalışma (`hive_flutter` + `connectivity_plus`):** Bodrum katlarda veya internetin çekmediği depolarda yapılan tüm okutmalar yerel Hive kuyruğunda saklanır; internet gelince Cloudflare D1 ile otomatik eşitlenir.

## Öne Çıkan Saha Özellikleri

- **Endüstriyel Hızda QR Okuyucu (`mobile_scanner`):** Düz seri numarası (`OX-2025-00101`) veya URL formatındaki (`https://gaz.firma.com/t/...`) mevcut QR kodları ham metin (`raw_qr_value`) üzerinden eşleştirir.
- **Flaş & Geri Bildirim:** Kamera içi Flaş (Torch), `HapticFeedback.mediumImpact()` titreşim + özel onay bip sesi (`assets/sounds/scan_beep.wav`).
- **Tekli ve Seri Okutma Modu:** 15–20+ tüpü arka arkaya ekrana dokunmadan okutma + **2 saniyelik debounce** çift okuma koruması.
- **Kayıtsız QR İçin Hızlı Tanımlama:** Sistemde bulunmayan QR okutulduğunda otomatik açılan **"Yeni Tüp Tanımla"** alt penceresi.
- **4 Temel El Terminali İşlemi:** Depoya Giriş (Dolu/Boş), Müşteriye Teslim (Zimmet), Müşteriden Boş İade Alma (Araca veya Depoya), Dolum Güncelleme (Boş → Dolu).
- **4 Sekmeli Arayüz:** `Tara`, `Depo Stoğu`, `Müşteriler`, `Hareketler`.
- **Yönetici Araçları:** Yeni müşteri & gaz türü ekleme, CSV toplu içe aktarma ([ornek_tupler.csv](supabase/ornek_tupler.csv)) ve çalışan bazlı günlük raporlar.

## Test / Başlangıç Kullanıcıları (Canlı Cloudflare D1'de Hazır)

| Ad-Soyad | Kullanıcı Adı | Rol | PIN | Araç Plakası |
| :--- | :--- | :--- | :--- | :--- |
| Ahmet Yılmaz | `admin` | Yönetici | `1234` | — |
| Mehmet Kaya | `mehmet` | Saha / Depo Çalışanı | `1111` | `34 GAZ 102` |
| Mustafa Demir | `mustafa` | Saha / Depo Çalışanı | `2222` | `34 GAZ 103` |
| Ali Çelik | `ali` | Saha / Depo Çalışanı | `3333` | `34 GAZ 104` |

## Android APK Kurulumu

Üretilen kurulum dosyası:
```
build/app/outputs/flutter-apk/app-release.apk
```
Uygulama canlı Cloudflare Worker URL'si (`https://gaz-takip-api.ogulcankaratas185.workers.dev`) ön tanımlı olarak derlenmiştir; kurup giriş yaptığınız anda canlı Cloudflare D1 veritabanı ve Durable Objects WebSocket üzerinden senkronize çalışır.
