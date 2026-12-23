# Bebek360 — proje notları (Claude için)

Bu dosya, claude.ai'daki tasarım sohbetinden Claude Code'a geçiş için yazıldı.
Her oturumda önce bunu oku.

## Ürün

Bebek360: doğum öncesi, doğum ve doğum sonrası bebeği 360° takip eden mobil uygulama.

- **Anne ve baba ilk aşamadan (gebelik) itibaren birlikte kullanır.** Kayıtlar kullanıcıya
  değil ortak bir aile/bebek kaydına bağlanır; her kayıtta kimin girdiği (Anne/Baba) tutulur
  ve gösterilir. Eş, davet kodu/linki ile aileye katılır.
- Gebelik döneminde bebek "beklenen" durumundadır; doğumla birlikte doğum sonrası moda geçer.
- Ahmet süreç (gebelik/bebek bakımı) konusunda uzman değil: her modülde önce kısa alan
  bilgisi ver, sonra kodla. Tıbbi içerik (aşı takvimi, persentiller, haftalık bilgi) Sağlık
  Bakanlığı ve WHO kaynaklarına dayanmalı; uydurma bilgi yok.
- Uygulama Türkçe öncelikli; tr/en/de/ru/fr çeviri dosyaları `assets/translations/` altında.
- İstek listesinin tamamı: `docs/kurulum.md` (ek gıda/alerji takibi, takvim, kaka/cilt/duygu
  simgeleri vb.).

## Teknik

- Flutter, Material 3, state: **provider** (mevcut kod). Arka uç: **Supabase** (Auth, Postgres,
  Realtime, Storage). Firebase tamamen kaldırıldı (2026-12-16); geçiş planı ve kararlar
  `docs/supabase-gecis.md`. Proje: `gjgrtycuuaslhcmlsjsu` (Smartlogy org, Free plan);
  URL ve publishable key `lib/config/supabase_config.dart`. Secret/service_role anahtarı
  uygulamaya konmaz.
- Hedef: çok akıcı ve animasyonlu, ama verimli. Mikro animasyonlar için implicit
  animations / `AnimatedSwitcher` / Hero; ileride hafta hafta bebek illüstrasyonu için Rive.
- Açılış: `RootGate` → giriş / aile kurma-katılma / ana ekran (FamilyProvider durumuna göre).
  `BabyProvider`, `ChangeNotifierProxyProvider` ile aileye bağlanır.
- Şema: `supabase/migrations/` (aile, üyeler, davet, bebek ve kayıt tabloları, RLS, RPC'ler:
  `create_family`, `ensure_invite`, `join_family`, `remove_member`, `delete_my_account`).
  `created_by` / `created_by_role` sunucuda tetikleyiciyle yazılır; bebek silinince kayıtları
  da silinir (cascade). Yayın: `supabase db push` (proje bağlı; `supabase link`).
- Veri katmanı `lib/data/`: `Db.watch` (son sonuç cihazda + sunucu + Realtime ile tazeleme),
  yazmalar `Outbox` kuyruğuna (SharedPreferences) gider, bağlantı varken sırayla gönderilir;
  ekran bekleyen yazmaları hemen görür (çevrimdışı çalışır). Kimlikler istemcide (UUID).
  Zamanlar UTC ISO metin (`data/row.dart`: `iso`, `ts`).
- Fotoğraflar: özel `photos` kovası, yol `{familyId}/{babyId}/...`; satırda yol saklanır,
  gösterimde süreli bağlantı (`PhotoService.signedUrl`).
- Hata bildirimleri `feedback` tablosunda; Supabase panelinden okunur.

## Tasarım dili

Tasarım tuvali (ekran mockup'ları + stil panosu):
https://claude.ai/artifact/XihYoqyPe4nhsa4p946mTB

Ekranlar: Gebelik · Bugün (hafta halkası, kalan gün, bebeğin bu haftaki boyu, yaklaşan
kontrol, hızlı erişim) · Tekme sayacı (10 hareket, halka dolar) · Doğum sonrası günlük
(özet kartları, çalışan emzirme zamanlayıcısı, Anne/Baba etiketli akış, "Kayıt ekle" FAB) ·
Eşini davet et (kod + link + QR) · Kız/Erkek tema varyantları.

Logo: `assets/images/logo.png` (tam logo, giriş ekranında). Uygulama simgesi
`assets/icons/app_icon.png` logodaki bebek işaretinden kırpıldı (yazısız);
`dart run flutter_launcher_icons` ile üretilir — araç `ios/Runner.xcodeproj/project.pbxproj`
içinde yanlış bir satırı değiştiriyor, çalıştırdıktan sonra o dosyayı geri al.

Kod karşılığı:
- `lib/theme/baby_palette.dart` — `BabyTheme { notr, kiz, erkek }`, renk paletleri,
  `AppColors` (sabit renkler), `AppMotion` (süreler/eğriler).
- `lib/theme/app_theme.dart` — `AppTheme.light/dark(babyTheme)`, Nunito tipografi,
  `BabyColors` ThemeExtension → widget'larda `context.baby.accent` vb.
- `lib/providers/theme_provider.dart` — `themeMode` + `babyTheme` (SharedPreferences'ta).
  Bebek kaydında cinsiyet seçilince `setBabyTheme` çağrılmalı (TODO).

Kurallar:
- **Tema:** cinsiyet seçilmedi/sürpriz → nötr (mercan `#D9654B`), kız → gül pembesi
  (`#D4668F`), erkek → gök mavisi (`#4F86C6`). Adaçayı `#2F6E60` ikincil vurgu ve "Baba"
  etiketi, açık vurgu tonu "Anne" etiketi. Sabit renk yazma; `Theme.of(context)` ve
  `context.baby` kullan.
- Beyaz metinli butonlar `palette.button` (4.5:1 kontrast). Metin kontrastı ≥ 4.5:1.
- Köşeler 16–28 px, butonlar stadium, dokunma alanı ≥ 44 px. Kartlar gölgesiz/çok hafif.
- Tipografi (Nunito): büyük sayı 34/w900, başlık 26/w900, kart başlığı 15/w800,
  gövde 14 (satır 1.45), yardımcı 12/w600.
- Hareket: hızlı 150 ms (dokunma), orta 250 ms (kart, sekme), yavaş 600 ms (halka dolumu,
  hafta geçişi); easeOutCubic; sayaç butonunda yay (easeOutBack); kartlar 40 ms arayla
  sırayla gelir; kayıt eklemede kısa haptik.
- Emoji yok; ikonlar çizgisel (outlined/rounded).

## Yol haritası

1. ✅ Tema altyapısı (3 bebek teması, açık/koyu, Nunito) + ayarlarda bebek teması seçimi
2. ✅ Bebek modeline cinsiyet + durum (beklenen/doğdu) + son adet / tahmini doğum tarihi
   (`lib/models/baby.dart`, hesaplar `lib/models/pregnancy.dart`, form `add_baby_screen.dart`)
3. ✅ Aile modeli: `families/{id}` altında üyeler ve bebek; davet kodu akışı
   (`models/family.dart`, `providers/family_provider.dart`, `screens/root_gate.dart`,
   `family_setup_screen.dart`, `invite_screen.dart`; kurallar artık `supabase/migrations`).
   Açık: davet linki için deep link, QR tarayıcı.
4. ✅ Gebelik ana ekranı (`pregnancy_today_screen.dart`), alt menü Bugün / Takvim /
   Kayıtlar / Aile (`home_screen.dart`, `calendar_screen.dart`). Kontrol/test haftaları
   `models/prenatal_schedule.dart` — kaynak: Sağlık Bakanlığı Doğum Öncesi Bakım Yönetim
   Rehberi (2018). Açık: "Bebeğin bu hafta" boy/kilo kartı (WHO fetal büyüme tablosu,
   Kiserud 2017, S1 Excel'den doğrulanınca), hızlı erişim (Tekme/Kasılma: adım 5).
5. ✅ Tekme sayacı (`kick_counter_screen.dart`, `models/kick_session.dart`; kayıtlar
   `babies/{id}/kicks`; kaynak ACOG PB 229 + SB rehberi) ve kasılma zamanlayıcı
   (`contraction_timer_screen.dart`, `models/contraction.dart`; oturum
   `babies/{id}/contractions`, her dokunuşta güncellenir, eş canlı görür; 5-1-1 ve
   37. hafta öncesi uyarısı). Yazmalar sunucu onayı beklemez (çevrimdışı çalışsın).
   Yarım sayım cihazda saklanır (`kickDraft.{babyId}`, 12 saate kadar) ve geri yüklenir.
6. ✅ Doğum modülü (Bugün ekranında "Doğuma hazırlık" kartı): hastane çantası
   (`hospital_bag_screen.dart`, `babies/{id}/bagItems`, eşler ortak işaretler), doğum planı
   (`birth_plan_screen.dart`, `babies/{id}/plans/birth`), "Bebek doğdu"
   (`birth_record_screen.dart` → `recordBirth`: durum doğdu + `birth` alanı + ilk büyüme
   ölçümü). Model `models/birth_prep.dart`. Aile sekmesi `family_screen.dart` (üyeler,
   davet, bebek, ayarlar). "Beni hatırla" yalnız e-postayı saklar (şifre saklanmaz).
7. ✅ Doğum sonrası günlük (`baby_today_screen.dart`): özet kartları, emzirme zamanlayıcısı
   (taraf dilimleri `segments`, taraf değiştir), uyku zamanlayıcısı, Anne/Baba etiketli canlı
   akış, "Kayıt ekle" (emzirme/biberon/bez/uyku, geçmiş saat). Model `models/daily_log.dart`;
   akış `BabyProvider.dayLog` (son 36 sa, 3 koleksiyon birleşik). Kayıtlar sekmesinde
   Beslenme/Bez/Uyku → `log_history_screen.dart`. Bebek seçici `widgets/baby_switcher.dart`,
   bebek silme (alt kayıtlarla) düzenleme ekranında. Uygulamada tıbbi eşik/norm yok.
   Seçili bebek cihazda aileye özel saklanır (`selectedBaby.{familyId}`).
8. ✅ Aşı takvimi (`models/vaccine_schedule.dart`, `vaccine_schedule_screen.dart`; kaynak SB
   Ulusal Çocukluk Dönemi Aşılama Takvimi 2026, asi_karti_2026.pdf; yapılan dozlar
   `babies/{id}/vaccineDoses/{dozId}`, eş düzeltirse `update` + `_touch`). Büyüme
   (`data/who_growth.dart` + üretilmiş `who_growth_tables.dart`: WHO 2006 LMS 0–24 ay,
   kilo/boy/baş, CDC kopyasından, WHO xlsx ile doğrulandı; `growth_chart_screen.dart`, fl_chart
   3/15/50/85/97 persentil). Hatırlatmalar yerel bildirim (`models/reminders.dart` planlar,
   `providers/reminder_provider.dart` eşitler, `services/notification_service.dart`): aşıdan
   3 gün önce + aşı günü, gebelik kontrol döneminin ilk günü, 10:00; ayar cihaza özel
   (Aile › Uygulama › Hatırlatmalar). Açık: 24 ay sonrası büyüme eğrisi yok; erken doğanlar
   için düzeltilmiş yaş yok. Eski aşı/büyüme ekranları silindi.
9. ✅ Kayıtlar sekmesi (`records_screen.dart`): bebeğin durumuna göre gruplar — gebelikte
   Gebelik (tekme/kasılma) · Doğuma hazırlık · Sağlık · Yakında; doğumdan sonra Günlük
   (beslenme/bez/uyku) · Sağlık (aşı/büyüme) · Rapor · Yakında. Her satırda canlı özet.
   İstatistik (`statistics_screen.dart`) canlı `dayLog` ile 7/14/30 gün grafikleri; hesap
   `models/log_stats.dart` (ortalamaya bugün katılmaz). `dayLog` tek dinleyicili akış:
   bir ekranda tek StreamBuilder. Sahte Anılar/Alerji ekranları silindi (alerji ek gıda
   takibiyle gelecek).
10. ✅ "Yakında" modülleri: ek gıda ve alerji (`models/food_trial.dart`,
    `food_trials_screen.dart`; denemeler `babies/{id}/foodTrials`, alerji işareti
    `foodAllergies/{foodKey}`; kaka/cilt/duygu işaretleri, 27 besinlik temel liste, 6 ay
    altı bilgi kartı — SB/DSÖ), ateş/ilaç/doktor (`models/health_log.dart`,
    `health_log_screen.dart`, `healthLogs`; değerlendirme/doz önerisi yok), anne kilo takibi
    (gebelikte; `models/mother_weight.dart`, `mother_weight_screen.dart`, `motherWeights`;
    hedef aralık yok). Ortak form parçaları `widgets/date_time_button.dart` (`DateTimeButton`,
    `SelectChip`, `FormSheet`: düğme klavyenin üstünde). Kurallar genel, değişiklik gerekmedi.
    Açık: Anılar (fotoğraf depolama kararı bekliyor).
11. ✅ Kalan küçük işler: üye çıkarma / aileden ayrılma (`FamilyProvider.removeMember`,
    kural `validRemoval`: kurucu eşi çıkarır, kurucu olmayan kendisi ayrılır, kurucu
    çıkarılamaz; aktif davet kodu da silinir), aşı sonrası belirti kaydı
    (`VaccineReaction`, doz kaydında `reactions`), doğum sonrası Takvim (yaklaşan/geciken
    aşılar, doktor ziyaretleri, ek gıda günlüğü "Elma · 2. gün" — `foodCalendar`), hata
    bildirimi (`feedback_screen.dart`, `feedback/{id}` yalnız oluşturulur, kimse okuyamaz;
    konsoldan bakılır). Eski `health_screen.dart` ve `profile_screen.dart` silindi.
    Kurallar değişti: yayınlanmadan üye çıkarma ve hata bildirimi çalışmaz.
12. Mağaza yayını (sürüyor): sıralı liste `docs/magaza-yayin.md`. Hesap silme
    (`delete_account_screen.dart`, `AuthProvider.deleteAccount`), iOS yalnız iPhone, Android
    kimliği `com.smartlogy.bebek360`, yayın imzası `android/key.properties` (git'e girmez).
    Gizlilik, destek ve hesap silme sayfaları `gh-pages` dalında (GitHub Pages); adresleri
    `config/app_links.dart`. Mağaza metin ve görselleri `store/`, örnek veri `tool/demo`.

Değerlendirilecek fikirler (Philips Pregnancy+/Baby+ gibi uygulamalardan ilham — yalnızca
fikir; metin, görsel ve 3D model kopyalanmaz): boyut karşılaştırması (meyve/hayvan),
göbek fotoğrafı günlüğü, doğum planı + hastane çantası, eşlerin eşleştiği bebek ismi listesi,
kontrol randevuları, kilo takibi, gelişim basamakları, ninni/beyaz gürültü.

## Çalışma tercihleri

- Cevaplar Türkçe, kısa ve doğrudan; kod blokları kopyala-yapıştır hazır, dosya yolu ve
  satır içi yorumlarla.
- Geliştirme makinesi macOS (Apple Silicon); Ahmet aynı zamanda Windows/.NET tarafında çalışıyor.
