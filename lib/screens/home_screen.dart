import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';
import 'add_baby_screen.dart';
import 'allergy_screen.dart';
import 'baby_dashboard_screen.dart';
import 'calendar_screen.dart';
import 'diaper_screen.dart';
import 'feeding_screen.dart';
import 'growth_screen.dart';
import 'moments_screen.dart';
import 'pregnancy_today_screen.dart';
import 'settings_screen.dart';
import 'sleep_screen.dart';
import 'statistics_screen.dart';
import 'vaccine_screen.dart';

/// Ana iskelet: Bugün / Takvim / Kayıtlar / Aile (tasarım tuvali).
/// Eski 10 sekmenin kayıt ekranları "Kayıtlar" altında listelenir.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  static const _tabs = <Widget>[
    TodayTab(),
    CalendarScreen(),
    RecordsScreen(),
    FamilyTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: AppMotion.medium,
        switchInCurve: AppMotion.curve,
        child: KeyedSubtree(key: ValueKey(_index), child: _tabs[_index]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          if (i == _index) return;
          HapticFeedback.selectionClick();
          setState(() => _index = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Bugün',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Takvim',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt_rounded),
            label: 'Kayıtlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Aile',
          ),
        ],
      ),
    );
  }
}

/// Seçili bebeğin durumuna göre gebelik ya da doğum sonrası ana ekran.
class TodayTab extends StatelessWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context) {
    final babies = context.watch<BabyProvider>();
    final baby = babies.selectedBaby;

    if (baby == null) {
      return babies.isLoading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : const _NoBaby();
    }
    if (baby.status == BabyStatus.expected) {
      return PregnancyTodayScreen(baby: baby);
    }
    // TODO(yol haritası 7): doğum sonrası ekran yeni tasarıma taşınacak.
    return Scaffold(
      appBar: AppBar(title: Text(baby.displayName)),
      body: const BabyDashboardScreen(),
    );
  }
}

class _NoBaby extends StatelessWidget {
  const _NoBaby();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final baby = context.baby;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.child_friendly_outlined, size: 56, color: baby.deep),
                const SizedBox(height: 16),
                Text('Bebeğinizi ekleyin',
                    style: text.headlineSmall
                        ?.copyWith(fontSize: 26, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text(
                  'Gebelikteyseniz son adet ya da tahmini doğum tarihini '
                  'girin; hafta hafta takip burada başlar.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium
                      ?.copyWith(height: 1.45, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: baby.button,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 52),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddBabyScreen()),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Bebek ekle'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Eski sekmelerdeki kayıt ekranları; doğum sonrası ekranlar 7. adımda
/// yeni tasarıma taşınacak.
class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  static final _items = <(IconData, String, Widget Function())>[
    (Icons.restaurant_outlined, 'Beslenme', () => const FeedingScreen()),
    (Icons.baby_changing_station_outlined, 'Bez', () => const DiaperScreen()),
    (Icons.bedtime_outlined, 'Uyku', () => const SleepScreen()),
    (Icons.trending_up_rounded, 'Gelişim', () => const GrowthScreen()),
    (Icons.photo_library_outlined, 'Anılar', () => const MomentsScreen()),
    (Icons.vaccines_outlined, 'Aşılar', () => const VaccineScreen()),
    (Icons.health_and_safety_outlined, 'Alerji', () => const AllergyScreen()),
    (Icons.bar_chart_rounded, 'İstatistik', () => const StatisticsScreen()),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıtlar')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final (icon, title, build) = _items[i];
          return Card(
            child: ListTile(
              minTileHeight: 56,
              leading: Icon(icon),
              title: Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: Text(title)),
                    body: build(),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Aile sekmesi: davet + üyeler ve ayarlar (şimdilik ayarlar ekranı).
class FamilyTab extends StatelessWidget {
  const FamilyTab({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Aile')),
        body: const SettingsScreen(),
      );
}
