import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../providers/locale_provider.dart';
import '../theme/baby_palette.dart';
import '../providers/auth_provider.dart';
import '../providers/family_provider.dart';
import 'invite_screen.dart';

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
              leading: const Icon(Icons.family_restroom_outlined),
              title: const Text('Aile ve davet'),
              subtitle: Text(
                context.watch<FamilyProvider>().family?.hasPartner ?? false
                    ? 'Eşin aileye katıldı'
                    : 'Eşini davet et',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InviteScreen()),
              ),
            ),
          ),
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
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Çıkış yap'),
              // RootGate çıkışı algılayıp giriş ekranına döner.
              onTap: () => context.read<AuthProvider>().signOut(),
            ),
          ),
        ],
      ),
    );
  }
}
