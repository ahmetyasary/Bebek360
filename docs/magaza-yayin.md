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
7. [ ] **A** İnceleme hesabı aç, içine örnek aile ve bebek koy
8. [ ] **A** Eşinle iki telefonda dene: koda katılma, kaydın anında görünmesi
9. [ ] **A+C** İnternetsiz kayıt, fotoğraf yükleme, hata bildirimi
10. [ ] **A+C** Android'de baştan sona deneme (derleniyor ve giriş ekranı açılıyor; giriş sonrası denenmedi). Emülatör: `Bebek360_Test`

## Aşama 3 — Hukuk ve gizlilik

11. [ ] **A** Politikadaki boşlukları doldur, hukukçuya onaylat
12. [ ] **A+C** Politikayı ve hesap silme sayfasını internette yayınla (Play, silme için de bir web adresi ister)
13. [ ] **C** Adresi `lib/config/app_links.dart` dosyasına yaz; hukukçu isterse kayıt ekranına açık rıza onayı ekle

## Aşama 4 — Mağaza hesapları ve sayfaları

14. [ ] **A** Google Play Console hesabı (yeni kişisel hesapta 12 kişiyle 14 günlük kapalı test gerekir; **erken başlat**)
15. [ ] **A** Android yayın anahtarı (aşağıda)
16. [ ] **C** Mağaza metni: ad, kısa/uzun açıklama, anahtar kelimeler
17. [ ] **C** Ekran görüntüleri (iPhone ve Android) + Play öne çıkan görsel
18. [ ] **A+C** App Store gizlilik beyanı, Play veri güvenliği formu, yaş sınırı, sağlık uygulaması beyanı

## Aşama 5 — Yayın

19. [ ] **C** Yeni sürümü yükle: TestFlight + Play kapalı test
20. [ ] **A** App Store incelemesine gönder
21. [ ] **A** Kapalı test bitince Play üretim erişimi iste ve yayınla

---

## Android yayın anahtarı

Bu komutu sen çalıştır; şifreyi terminale kendin yaz. Dosyayı ve şifreyi parola
yöneticinde yedekle. Repo herkese açık: ikisi de git'e girmemeli.

```bash
keytool -genkey -v -keystore ~/bebek360-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Sonra `android/key.properties` dosyasını oluştur (`.gitignore` içinde):

```properties
storeFile=/Users/ahmetyasary/bebek360-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Dosya yoksa yayın derlemesi debug anahtarıyla imzalanır; Play bunu kabul etmez.
