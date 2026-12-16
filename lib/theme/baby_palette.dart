import 'package:flutter/material.dart';

/// Bebeğin cinsiyetine göre seçilen tema.
/// - [notr]: cinsiyet seçilmedi / sürpriz (varsayılan, mercan)
/// - [kiz]: gül pembesi
/// - [erkek]: gök mavisi
enum BabyTheme { notr, kiz, erkek }

extension BabyThemeLabel on BabyTheme {
  String get label {
    switch (this) {
      case BabyTheme.notr:
        return 'Nötr';
      case BabyTheme.kiz:
        return 'Kız';
      case BabyTheme.erkek:
        return 'Erkek';
    }
  }
}

/// Tek bir temanın renk seti. Değerler tasarım tuvalindeki
/// "Tasarım dili" panosuyla birebir aynıdır.
@immutable
class BabyPalette {
  /// Ana vurgu rengi (halka, ikon zeminleri, büyük sayılar).
  final Color accent;

  /// Üzerine beyaz metin gelen butonlar için koyu vurgu (4.5:1 kontrast).
  final Color button;

  /// Açık vurgu zemini (avatar, etiket, illüstrasyon arka planı).
  final Color tint;

  /// Açık zemin üzerindeki vurgu metni / ikon rengi.
  final Color deep;

  /// Sayfa zemini.
  final Color ground;

  /// İllüstrasyonlarda yumuşak ara ton.
  final Color soft;

  const BabyPalette({
    required this.accent,
    required this.button,
    required this.tint,
    required this.deep,
    required this.ground,
    required this.soft,
  });

  static const notr = BabyPalette(
    accent: Color(0xFFD9654B),
    button: Color(0xFFC4543B),
    tint: Color(0xFFFBE3DB),
    deep: Color(0xFFA8432C),
    ground: Color(0xFFFAF7F2),
    soft: Color(0xFFE9967F),
  );

  static const kiz = BabyPalette(
    accent: Color(0xFFD4668F),
    button: Color(0xFFB84A74),
    tint: Color(0xFFFBE1EB),
    deep: Color(0xFF9C3A62),
    ground: Color(0xFFFCF6F8),
    soft: Color(0xFFE99BB8),
  );

  static const erkek = BabyPalette(
    accent: Color(0xFF4F86C6),
    button: Color(0xFF3A6EA8),
    tint: Color(0xFFDDEAF7),
    deep: Color(0xFF2C5A8C),
    ground: Color(0xFFF5F8FC),
    soft: Color(0xFF8DB3DE),
  );

  static BabyPalette of(BabyTheme theme) {
    switch (theme) {
      case BabyTheme.notr:
        return notr;
      case BabyTheme.kiz:
        return kiz;
      case BabyTheme.erkek:
        return erkek;
    }
  }

  /// Tema geçişinde renkleri yumuşakça karıştırmak için.
  static BabyPalette lerp(BabyPalette a, BabyPalette b, double t) {
    return BabyPalette(
      accent: Color.lerp(a.accent, b.accent, t)!,
      button: Color.lerp(a.button, b.button, t)!,
      tint: Color.lerp(a.tint, b.tint, t)!,
      deep: Color.lerp(a.deep, b.deep, t)!,
      ground: Color.lerp(a.ground, b.ground, t)!,
      soft: Color.lerp(a.soft, b.soft, t)!,
    );
  }
}

/// Üç temada da sabit kalan renkler.
class AppColors {
  AppColors._();

  static const ink = Color(0xFF26222E); // ana metin
  static const inkSoft = Color(0xFF3E3947); // gövde metni
  static const muted = Color(0xFF6E6878); // yardımcı metin (zemin üzerinde 5:1)
  static const line = Color(0xFFEEE8DF); // ayırıcı
  static const track = Color(0xFFF1ECE4); // ilerleme halkası boş kısmı
  static const surface = Color(0xFFFFFFFF); // kartlar

  // İkincil vurgu: adaçayı (kontroller, takvim, "Baba" etiketi)
  static const sage = Color(0xFF2F6E60);
  static const sageTint = Color(0xFFDDEDE8);
  static const sageInk = Color(0xFF1F4A40); // adaçayı zemin üzerinde başlık
  static const sageInkSoft =
      Color(0xFF2F5E53); // adaçayı zemin üzerinde yardımcı

  // Kayıt türü renkleri (akış listesindeki noktalar)
  static const sleep = Color(0xFF8A7BB0);
  static const diaper = Color(0xFFC9A227);
}

/// Animasyon süreleri ve eğrileri (tasarım dili > Hareket).
class AppMotion {
  AppMotion._();

  static const fast = Duration(milliseconds: 150); // dokunma geri bildirimi
  static const medium = Duration(milliseconds: 250); // kart açılması, sekme
  static const slow = Duration(milliseconds: 600); // halka dolumu, hafta geçişi
  static const stagger = Duration(milliseconds: 40); // kartların sırayla gelişi

  static const curve = Curves.easeOutCubic;
  static const spring = Curves.easeOutBack; // sayaç butonu yaylanması
}
