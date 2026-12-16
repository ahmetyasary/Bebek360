import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';

/// Açık/koyu mod + bebeğin cinsiyetine göre renk teması.
///
/// - [themeMode]: Sistem / Açık / Koyu (tercihler menüsünde)
/// - [babyTheme]: Nötr (cinsiyet seçilmedi) / Kız (pembe) / Erkek (mavi)
///
/// Bebek kaydında cinsiyet seçilince [setBabyTheme] çağrılır.
/// MaterialApp temayı kendisi animasyonla değiştirir (AnimatedTheme).
class ThemeProvider with ChangeNotifier {
  static const _modeKey = 'themeMode';
  static const _babyThemeKey = 'babyTheme';

  final SharedPreferences _prefs;
  ThemeMode _themeMode;
  BabyTheme _babyTheme;

  ThemeProvider(this._prefs)
      : _themeMode = ThemeMode.values.firstWhere(
          (mode) =>
              mode.toString() ==
              (_prefs.getString(_modeKey) ?? ThemeMode.system.toString()),
          orElse: () => ThemeMode.system,
        ),
        _babyTheme = BabyTheme.values.firstWhere(
          (t) => t.name == _prefs.getString(_babyThemeKey),
          orElse: () => BabyTheme.notr,
        );

  ThemeMode get themeMode => _themeMode;
  BabyTheme get babyTheme => _babyTheme;
  BabyPalette get palette => BabyPalette.of(_babyTheme);

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    _prefs.setString(_modeKey, mode.toString());
    notifyListeners();
  }

  void setBabyTheme(BabyTheme theme) {
    if (theme == _babyTheme) return;
    _babyTheme = theme;
    _prefs.setString(_babyThemeKey, theme.name);
    notifyListeners();
  }

  ThemeData get lightTheme => AppTheme.light(_babyTheme);
  ThemeData get darkTheme => AppTheme.dark(_babyTheme);
}
