# Mağaza yayını — sıralı iş listesi

App Store ve Google Play için. **C** = Claude yapar, **A** = Ahmet yapar.
Sıra önemlidir: üstteki bitmeden alttakine geçmek işi tekrar ettirir.

## Aşama 1 — Uygulamadaki eksikler

1. [x] **C** Hesap silme ekranı (iki mağaza da şart koşuyor)
2. [x] **C** iOS yalnız iPhone (iPad'de denenmedi)
3. [x] **C** Android: paket kimliği `com.smartlogy.bebek360`, internet izni, uygulama adı, derleme araçları
4. [x] **C** Gizlilik politikası taslağı (`gizlilik-politikasi.md`)
5. [x] **C** Hesap silme düzeltmesi sunucuya yüklendi (`20261223000000_hesap_silme.sql`)

## Aşama 2 — Doğrulama

6. [ ] **A** `supabase/tests/rls_test.sql` dosyasını SQL Editor'da çalıştır (26 kontrol, "HATA" çıkmamalı)
7. [x] **A+C** İnceleme hesabı ve örnek bebek (inceleme bitene kadar silinmez, şifresi değişmez)
8. [ ] **A** Eşinle iki telefonda dene: koda katılma, kaydın anında görünmesi
9. [ ] **A+C** İnternetsiz kayıt, fotoğraf yükleme, hata bildirimi
10. [ ] **A+C** Android'de baştan sona deneme (derleniyor ve giriş ekranı açılıyor; giriş sonrası denenmedi). Emülatör: `Bebek360_Test`

## Aşama 3 — Hukuk ve gizlilik

11. [ ] **A** Yayındaki politikayı hukukçuya onaylat (yayınlandı, hukukçu görmedi; yurt dışına aktarım dayanağı yazılmadı)
12. [x] **C** Politikayı ve hesap silme sayfasını internette yayınla (Play, silme için de bir web adresi ister)
13. [x] **C** Adresler `lib/config/app_links.dart` içinde; kayıt ekranında açık rıza onayı

## Aşama 4 — Mağaza hesapları ve sayfaları

14. [x] **A** Google Play Console hesabı var. Üretim erişimi için en az 12 kişiyle 14 günlük kapalı test **şart** (panelde yazıyor)
15. [x] **C** Android yayın anahtarı (aşağıda)
16. [x] **C** Mağaza metni: `store/metinler.md`
17. [x] **C** Ekran görüntüleri: `store/ios`, `store/play` (`store/render.py`; örnek veri `tool/demo`)
18. [ ] **A+C** Mağaza formları
    - [x] App Store: gizlilik beyanı, içerik hakları, yaş sınırı 13+, ücretsiz, yalnız Türkiye
    - [x] Play: gizlilik, reklam, sağlık beyanı, mağaza metni/görselleri, kategori (Ebeveynlik), iletişim
    - [x] Play veri güvenliği
    - [x] İnceleme hesabı bilgileri (iki mağazada)
    - [x] Play içerik derecelendirmesi (IARC): PEGI 3 / tüm yaşlar
    - [x] Play hedef kitle 18+
    - [x] Play görsellerinin yapay zekâ beyanı (logo yapay zekâ: simge ve kapak etiketli)

## Aşama 5 — Yayın

19. [x] **A+C** Sürüm 1.0.0+3 iki mağazaya yüklendi; Play kapalı testi (Alpha, Türkiye, "Tester" listesi 5 kişi) 23 Aralık 2026'da Google incelemesine gönderildi
20. [x] **C** App Store incelemesine gönderildi (23 Aralık 2026, 1.0.0 derleme 3; onaylanınca otomatik yayınlanır)
21. [ ] **A** Test kullanıcısını en az 12'ye çıkar (7 kişi daha); 12 kişi katıldıktan 14 gün sonra Play üretim erişimi iste

---

## Android yayın anahtarı

Anahtar repo dışında: `~/MyApps/bebek360-signing/` (`bebek360-upload.jks` ve şifreyi
içeren `key.properties.backup`). Bu klasörü parola yöneticisinde ya da güvenli bir
yerde yedekle. Repo herkese açık: anahtar ve şifre git'e girmemeli.

Derleme `android/key.properties` dosyasını okur (`.gitignore` içinde). Dosya yoksa
yayın derlemesi debug anahtarıyla imzalanır; Play bunu kabul etmez.
