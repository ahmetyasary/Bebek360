# Firebase → Supabase geçiş planı

Karar (Ahmet, 2026-12-16): Firebase bırakılıyor; giriş, veritabanı, canlı akış ve dosya
depolama Supabase'e geçer. Proje: Smartlogy organizasyonundaki
`gjgrtycuuaslhcmlsjsu` (West EU / Paris, Free plan).

Kararlar (2026-12-16):
- Çevrimdışı: **yerel kuyruk yazılacak** (kayıtlar cihaza, bağlantı gelince sunucuya).
- Mevcut veri: **elle yeniden girilecek**; Anne ve Baba yeniden kayıt olur.
- Firebase **tamamen kaldırılacak** (Messaging dahil; uzaktan push gerekirse sonra).

## Ne neye karşılık gelir

| Firebase | Supabase |
|---|---|
| Auth (e-posta/şifre) | Supabase Auth (e-posta/şifre) |
| Firestore koleksiyonları | Postgres tabloları |
| `firestore.rules` | RLS politikaları + `security definer` fonksiyonlar |
| `.snapshots()` canlı akış | Realtime (`supabase.from(...).stream()`) |
| Storage (kurulu değildi) | Storage, özel `photos` kovası (1 GB ücretsiz) |
| Kural testleri (emülatör, Java) | SQL testleri (`supabase test db`, Docker) |
| Çevrimdışı önbellek (hazır) | **Yok** — kendimiz yazacağız (aşağıda) |
| Messaging | Kodda hiç kullanılmıyor; hatırlatmalar zaten yerel bildirim |

## Tablolar (taslak)

Her kayıt tablosunda ortak sütunlar: `id uuid`, `baby_id`, `created_by uuid`,
`created_by_role ('anne'|'baba')`, `created_at`, `updated_at`.

- `families` (id, name, created_by, created_at)
- `family_members` (family_id, user_id, role, display_name, joined_at) — PK (family_id, user_id)
- `invites` (code PK, family_id, created_by, expires_at)
- `babies` (family_id, name, status beklenen/doğdu, gender, lmp, due_date, birth jsonb…)
- Gebelik: `kicks`, `contractions`, `mother_weights`
- Doğuma hazırlık: `bag_items`, `birth_plans` (bebek başına tek satır)
- Günlük: `feedings` (segments jsonb), `diapers`, `sleeps`
- Sağlık: `vaccine_doses` (PK baby_id+dose_id, reactions text[]), `growth`, `health_logs`
- Ek gıda: `food_trials`, `food_allergies` (PK baby_id+food_key)
- `feedback` (yalnız insert; kimse okuyamaz)

## Güvenlik (RLS)

- `is_member(family_id)` ve `can_access_baby(baby_id)` yardımcı fonksiyonları.
- Kayıt tablolarında: aile üyesi okur/ekler/günceller/siler; `created_by = auth.uid()` zorunlu.
- Aileye katılma, üye çıkarma, davet kodu üretme, aile kurma: RPC fonksiyonları
  (`create_family`, `create_invite`, `join_family(code, role)`, `remove_member(uid)`).
  Firestore'daki karmaşık `validRemoval` kuralı burada okunur bir SQL fonksiyonu olur.
- Storage: yol `{family_id}/{baby_id}/…`, yalnız aile üyeleri.

## Çevrimdışı

Firestore yazmaları sunucu onayı beklemeden çalışıyordu (tekme sayacı, emzirme). Supabase'de
bu yok. Plan: yazmalar önce yerel bir kuyruğa (outbox) girer, bağlantı gelince sırayla
gönderilir; ekran kayıtları hemen gösterir. Okumalar son alınan veriyi cihazda tutar.

## Adımlar

1. Şema + RLS + RPC'ler (`supabase/migrations/`), SQL testleri.
2. `supabase_flutter`, yapılandırma (URL + publishable key), `AuthProvider`.
3. `FamilyProvider`: kurma, davet, katılma, çıkarma — RPC'lerle.
4. `BabyProvider` ve modeller: tüm kayıt tabloları, `dayLog` (3 tablo birleşik akış).
5. Hata bildirimi, fotoğraf servisi → Supabase Storage.
6. Çevrimdışı kuyruk.
7. Firebase paketleri, `firebase_options.dart`, `firestore.rules`, `storage.rules`,
   `test/rules` silinir; kullanılmayan eski modeller silinir; CLAUDE.md güncellenir.
8. Simülatörde uçtan uca deneme; Anne ve Baba yeniden kayıt olur, Nil yeniden girilir.

## Ahmet'in yapması gerekenler

- Supabase panelinden **publishable (anon) key** (Project Settings › API Keys) — uygulamaya
  gömülmesi güvenli anahtardır; `service_role`/secret key **verilmez**.
- Terminalde bir kez: `supabase login` ve `supabase link --project-ref gjgrtycuuaslhcmlsjsu`
  (veritabanı şifresini kendin girersin).
- Auth › Sign In / Providers: e-posta onayı. Ücretsiz planın dahili e-posta gönderimi saatte
  birkaç e-postayla sınırlı; geliştirme süresince onayı kapatmak işi kolaylaştırır.
- Yerel testler için Docker Desktop açık olmalı.

## Bilinen sınırlar (Free plan)

- 500 MB veritabanı, 1 GB dosya, 5 GB çıkış trafiği/ay.
- 7 gün hiç istek gelmezse proje duraklatılır; panelden yeniden başlatılır.
- Günlük yedek yok (Pro'da var); önemli veriyi ara ara dışa aktarmak gerekir.
