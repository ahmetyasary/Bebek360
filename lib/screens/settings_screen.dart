import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_links.dart';
import '../providers/theme_provider.dart';
import '../providers/locale_provider.dart';
import '../theme/baby_palette.dart';
import '../providers/auth_provider.dart';
import 'delete_account_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final localeProvider = Provider.of<LocaleProvider>(context);

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: const Text('Tema'),
              trailing: DropdownButton<ThemeMode>(
                value: themeProvider.themeMode,
                onChanged: (ThemeMode? mode) {
                  if (mode != null) {
                    themeProvider.setThemeMode(mode);
                  }
                },
                items: const [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text('Sistem'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text('Açık'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text('Koyu'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Bebeğin cinsiyetine göre renk teması (nötr / kız / erkek)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bebek teması',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Cinsiyet seçilmediyse nötr tema kullanılır.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<BabyTheme>(
                      showSelectedIcon: false,
                      segments: BabyTheme.values
                          .map((t) => ButtonSegment<BabyTheme>(
                                value: t,
                                label: Text(t.label),
                                icon: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: BabyPalette.of(t).accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ))
                          .toList(),
                      selected: {themeProvider.babyTheme},
                      onSelectionChanged: (s) =>
                          themeProvider.setBabyTheme(s.first),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              title: const Text('Dil'),
              trailing: DropdownButton<String>(
                value: localeProvider.locale.languageCode,
                onChanged: (String? languageCode) {
                  if (languageCode != null) {
                    localeProvider.setLocale(Locale(languageCode));
                  }
                },
                items: LocaleProvider.supportedLanguages.entries
                    .map(
                      (e) => DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          if (AppLinks.privacyPolicy.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Gizlilik politikası'),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () => launchUrl(Uri.parse(AppLinks.privacyPolicy),
                    mode: LaunchMode.externalApplication),
              ),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Çıkış yap'),
              // RootGate giriş ekranına döner; ayarlar üstte kalmasın.
              onTap: () async {
                final navigator = Navigator.of(context);
                await context.read<AuthProvider>().signOut();
                navigator.popUntil((r) => r.isFirst);
              },
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.delete_forever_outlined,
                  color: Theme.of(context).colorScheme.error),
              title: Text('Hesabımı sil',
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const DeleteAccountScreen())),
            ),
          ),
        ],
      ),
    );
  }
}
