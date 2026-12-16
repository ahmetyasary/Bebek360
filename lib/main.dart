import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config/supabase_config.dart';
import 'data/db.dart';
import 'providers/reminder_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/baby_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/family_provider.dart';
import 'screens/root_gate.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Oturum cihazda saklanır; çevrimdışı açılışta da kullanıcı içeride kalır.
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  final prefs = await SharedPreferences.getInstance();
  Db.instance = Db(Supabase.instance.client, prefs);
  runApp(MyApp(prefs: prefs));
}

class MyApp extends StatelessWidget {
  final SharedPreferences prefs;

  const MyApp({
    super.key,
    required this.prefs,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(prefs),
        ),
        ChangeNotifierProvider(
          create: (_) => LocaleProvider(prefs),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(prefs),
        ),
        ChangeNotifierProvider(
          create: (_) => FamilyProvider(),
        ),
        // Aile / kullanıcı değişince bebek verisini o aileye bağla.
        ChangeNotifierProxyProvider<FamilyProvider, BabyProvider>(
          create: (_) => BabyProvider(),
          update: (_, family, babies) => babies!
            ..bind(
              familyId: family.familyId,
              uid: family.uid,
              role: family.me?.role,
            ),
        ),
        // Aşı/gebelik hatırlatmaları bebek listesini ve aşı kayıtlarını izler.
        ChangeNotifierProxyProvider<BabyProvider, ReminderProvider>(
          create: (_) => ReminderProvider(prefs),
          update: (_, babies, reminders) => reminders!..attach(babies),
        ),
      ],
      child: Consumer2<ThemeProvider, LocaleProvider>(
        builder: (context, themeProvider, localeProvider, child) {
          return MaterialApp(
            title: 'Bebek360',
            theme: themeProvider.lightTheme,
            darkTheme: themeProvider.darkTheme,
            themeMode: themeProvider.themeMode,
            locale: localeProvider.locale,
            supportedLocales: LocaleProvider.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const RootGate(),
          );
        },
      ),
    );
  }
}
