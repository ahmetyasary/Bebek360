import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';
import 'add_baby_screen.dart';
import 'baby_today_screen.dart';
import 'calendar_screen.dart';
import 'family_screen.dart';
import 'pregnancy_today_screen.dart';
import 'records_screen.dart';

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
    return BabyTodayScreen(key: ValueKey(baby.id), baby: baby);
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

/// Aile sekmesi: üyeler, davet, bebek, ayarlar.
class FamilyTab extends StatelessWidget {
  const FamilyTab({super.key});

  @override
  Widget build(BuildContext context) => const FamilyScreen();
}
