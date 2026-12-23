// Mağaza ekran görüntüleri için: uygulamayı örnek veriyle açar.
// Önce: python3 tool/demo/server.py [gebelik|bebek]
// Sonra: flutter run -t tool/demo/main_demo.dart
// Gerçek sunucuya bağlanmaz.
import 'package:bebek360/data/db.dart';
import 'package:bebek360/main.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsApp.debugAllowBannerOverride = false;
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  await Supabase.initialize(
      url: 'http://127.0.0.1:8765', publishableKey: 'demo');
  await Supabase.instance.client.auth
      .signInWithPassword(email: 'demo@example.invalid', password: 'demo');
  Db.instance = Db(Supabase.instance.client, prefs);
  runApp(MyApp(prefs: prefs));
}
