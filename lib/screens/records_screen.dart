import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/birth_prep.dart';
import '../models/contraction.dart';
import '../models/daily_log.dart';
import '../models/food_trial.dart';
import '../models/growth.dart';
import '../models/health_log.dart';
import '../models/kick_session.dart';
import '../models/mother_weight.dart';
import '../models/vaccine_schedule.dart';
import '../providers/baby_provider.dart';
import '../widgets/baby_switcher.dart';
import '../widgets/section_card.dart';
import '../widgets/stagger_in.dart';
import 'baby_today_screen.dart' show hm;
import 'birth_plan_screen.dart';
import 'contraction_timer_screen.dart';
import 'food_trials_screen.dart';
import 'growth_chart_screen.dart';
import 'health_log_screen.dart';
import 'hospital_bag_screen.dart';
import 'kick_counter_screen.dart';
import 'log_history_screen.dart';
import 'mother_weight_screen.dart';
import 'statistics_screen.dart';
import 'vaccine_schedule_screen.dart';

/// Kayıtlar sekmesi: bebeğin durumuna göre gruplanmış kayıt ekranları,
/// her satırda canlı kısa özet.
class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  String? _key;
  // Doğum sonrası
  Stream<DayLog>? _day;
  Stream<Map<String, DoseRecord>>? _doses;
  Stream<List<Growth>>? _growth;
  Stream<List<FoodTrial>>? _foods;
  Stream<List<HealthEntry>>? _health;
  // Gebelik
  Stream<List<KickSession>>? _kicks;
  Stream<List<ContractionSession>>? _contractions;
  Stream<List<BagItem>>? _bag;
  Stream<(BirthPlan, bool)>? _plan;
  Stream<List<MotherWeight>>? _weights;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final baby = context.watch<BabyProvider>().selectedBaby;
    final key = baby == null ? null : '${baby.id}/${baby.status.name}';
    if (key == _key) return;
    _key = key;
    final p = context.read<BabyProvider>();
    final born = baby?.status == BabyStatus.born;
    _day = baby != null && born ? p.dayLog(baby.id) : null;
    _doses = baby != null && born ? p.doseRecords(baby.id) : null;
    _growth = baby != null && born ? p.growthLog(baby.id) : null;
    _foods = baby != null && born ? p.foodTrials(baby.id) : null;
    _health = baby != null && born ? p.healthLog(baby.id, limit: 1) : null;
    _kicks = baby != null && !born ? p.kickSessions(baby.id, limit: 1) : null;
    _contractions =
        baby != null && !born ? p.contractionSessions(baby.id, limit: 1) : null;
    _bag = baby != null && !born ? p.bagItems(baby.id) : null;
    _plan = baby != null && !born ? p.birthPlan(baby.id) : null;
    _weights = baby != null && !born ? p.motherWeights(baby.id) : null;
  }

  void _open(Widget screen, {String? title}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => title == null
          ? screen
          : Scaffold(appBar: AppBar(title: Text(title)), body: screen),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final baby = context.watch<BabyProvider>().selectedBaby;
    if (baby == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kayıtlar')),
        body: const Center(child: Text('Önce bebek ekleyin')),
      );
    }
    final born = baby.status == BabyStatus.born;
    final sections = born ? _bornSections(baby) : _pregnancySections(baby);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kayıtlar'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, maxWidth: 180),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: BabySwitcher(
                    baby: baby,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (var i = 0; i < sections.length; i++)
            StaggerIn(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: sections[i],
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _bornSections(Baby baby) {
    final birth = baby.birthDate!;
    return [
      // dayLog tek dinleyicili akış: bölüm tek StreamBuilder ile çizilir.
      _Live<DayLog>(
        stream: _day,
        builder: (log) {
          final s = log?.summary(DateTime.now());
          final sleeping = log?.activeSleep != null;
          return SectionCard(title: 'GÜNLÜK', children: [
            _RecordRow(
              icon: Icons.restaurant_outlined,
              title: 'Beslenme',
              subtitle: s == null
                  ? null
                  : s.feedCount == 0
                      ? 'Bugün kayıt yok'
                      : 'Bugün ${s.feedCount} kez · son ${hm(s.lastFeedAt!)}',
              onTap: () => _open(const LogHistoryScreen(kind: LogKind.feeding),
                  title: 'Beslenme'),
            ),
            _RecordRow(
              icon: Icons.baby_changing_station_outlined,
              title: 'Bez',
              subtitle: s == null
                  ? null
                  : s.diaperCount == 0
                      ? 'Bugün kayıt yok'
                      : 'Bugün ${s.diaperCount} · ıslak ${s.wet}, kirli ${s.dirty}',
              onTap: () => _open(const LogHistoryScreen(kind: LogKind.diaper),
                  title: 'Bez'),
            ),
            _RecordRow(
              icon: Icons.bedtime_outlined,
              title: 'Uyku',
              subtitle: s == null
                  ? null
                  : sleeping
                      ? 'Şu an uyuyor'
                      : s.sleepTotal == Duration.zero
                          ? 'Bugün kayıt yok'
                          : 'Bugün ${formatDuration(s.sleepTotal)}',
              onTap: () => _open(const LogHistoryScreen(kind: LogKind.sleep),
                  title: 'Uyku'),
              showDivider: false,
            ),
          ]);
        },
      ),
      SectionCard(title: 'SAĞLIK', children: [
        _Live<Map<String, DoseRecord>>(
          stream: _doses,
          builder: (records) => _RecordRow(
            icon: Icons.vaccines_outlined,
            title: 'Aşı takvimi',
            subtitle: records == null ? null : _vaccineLine(birth, records),
            onTap: () =>
                _open(const VaccineScheduleScreen(), title: 'Aşı takvimi'),
          ),
        ),
        _Live<List<Growth>>(
          stream: _growth,
          builder: (list) => _RecordRow(
            icon: Icons.trending_up_rounded,
            title: 'Büyüme',
            subtitle: list == null ? null : _growthLine(list),
            onTap: () => _open(const GrowthChartScreen(), title: 'Büyüme'),
          ),
        ),
        _Live<List<FoodTrial>>(
          stream: _foods,
          builder: (list) => _RecordRow(
            icon: Icons.restaurant_menu_outlined,
            title: 'Ek gıda ve alerji',
            subtitle: list == null ? null : _foodLine(list),
            onTap: () =>
                _open(const FoodTrialsScreen(), title: 'Ek gıda ve alerji'),
          ),
        ),
        _Live<List<HealthEntry>>(
          stream: _health,
          builder: (list) => _RecordRow(
            icon: Icons.medical_services_outlined,
            title: 'Ateş, ilaç, doktor',
            subtitle: list == null
                ? null
                : list.isEmpty
                    ? 'Henüz kayıt yok'
                    : _healthLine(list.first),
            onTap: () =>
                _open(const HealthLogScreen(), title: 'Ateş, ilaç, doktor'),
            showDivider: false,
          ),
        ),
      ]),
      SectionCard(title: 'RAPOR', children: [
        _RecordRow(
          icon: Icons.bar_chart_rounded,
          title: 'İstatistik',
          subtitle: 'Son 7, 14 ya da 30 günün grafikleri',
          onTap: () => _open(const StatisticsScreen(), title: 'İstatistik'),
          showDivider: false,
        ),
      ]),
      const _ComingSoon(items: [
        (Icons.photo_library_outlined, 'Anılar', 'Fotoğraf günlüğü'),
      ]),
    ];
  }

  List<Widget> _pregnancySections(Baby baby) => [
        SectionCard(title: 'GEBELİK', children: [
          _Live<List<KickSession>>(
            stream: _kicks,
            builder: (list) => _RecordRow(
              icon: Icons.touch_app_outlined,
              title: 'Tekme sayımı',
              subtitle: list == null
                  ? null
                  : list.isEmpty
                      ? 'Henüz sayım yok'
                      : _kickLine(list.first),
              onTap: () => _open(KickCounterScreen(baby: baby)),
            ),
          ),
          _Live<List<ContractionSession>>(
            stream: _contractions,
            builder: (list) => _RecordRow(
              icon: Icons.timer_outlined,
              title: 'Kasılmalar',
              subtitle: list == null
                  ? null
                  : list.isEmpty
                      ? 'Henüz kayıt yok'
                      : _contractionLine(list.first),
              onTap: () => _open(ContractionTimerScreen(baby: baby)),
            ),
          ),
          _Live<List<MotherWeight>>(
            stream: _weights,
            builder: (list) => _RecordRow(
              icon: Icons.monitor_weight_outlined,
              title: 'Anne kilo takibi',
              subtitle: list == null ? null : _weightLine(list),
              onTap: () => _open(MotherWeightScreen(baby: baby)),
              showDivider: false,
            ),
          ),
        ]),
        SectionCard(title: 'DOĞUMA HAZIRLIK', children: [
          _Live<List<BagItem>>(
            stream: _bag,
            builder: (items) => _RecordRow(
              icon: Icons.luggage_outlined,
              title: 'Hastane çantası',
              subtitle: items == null
                  ? null
                  : items.isEmpty
                      ? 'Liste boş'
                      : '${items.where((i) => i.checked).length} / ${items.length} hazır',
              onTap: () => _open(HospitalBagScreen(baby: baby)),
            ),
          ),
          _Live<(BirthPlan, bool)>(
            stream: _plan,
            builder: (plan) => _RecordRow(
              icon: Icons.assignment_outlined,
              title: 'Doğum planı',
              subtitle: plan == null
                  ? null
                  : plan.$2
                      ? 'Kaydedildi'
                      : 'Henüz yazılmadı',
              onTap: () => _open(BirthPlanScreen(baby: baby)),
              showDivider: false,
            ),
          ),
        ]),
        SectionCard(title: 'SAĞLIK', children: [
          _RecordRow(
            icon: Icons.vaccines_outlined,
            title: 'Aşı takvimi',
            subtitle: 'Doğumdan sonra tarihleriyle görünür',
            onTap: () =>
                _open(const VaccineScheduleScreen(), title: 'Aşı takvimi'),
            showDivider: false,
          ),
        ]),
        const _ComingSoon(items: [
          (Icons.photo_library_outlined, 'Anılar', 'Göbek fotoğrafı günlüğü'),
        ]),
      ];

  String _vaccineLine(DateTime birth, Map<String, DoseRecord> records) {
    final now = DateTime.now();
    final open = kVaccineSchedule.where((d) => !records.containsKey(d.id));
    final overdue = open
        .where((d) => doseStatus(d, birth, null, now) == DoseStatus.overdue)
        .length;
    if (open.isEmpty) return 'Tüm dozlar işaretli';
    final next = open.reduce((a, b) => a.ageMonths <= b.ageMonths ? a : b);
    final days = next
        .dueDate(birth)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    final when = days < 0
        ? '${-days} gün geçti'
        : days == 0
            ? 'bugün'
            : '$days gün sonra';
    return [
      'Sıradaki: ${next.vaccine.code} ${next.dose} · $when',
      if (overdue > 1) '$overdue doz işaretsiz',
    ].join(' · ');
  }

  String _growthLine(List<Growth> list) {
    if (list.isEmpty) return 'Henüz ölçüm yok';
    String n(double v, int d) => v.toStringAsFixed(d).replaceAll('.', ',');
    final w = list.lastWhere((g) => g.weight != null, orElse: () => list.last);
    final h = list.lastWhere((g) => g.height != null, orElse: () => list.last);
    return [
      if (w.weight != null) '${n(w.weight!, 2)} kg',
      if (h.height != null) '${n(h.height!, 1)} cm',
    ].join(' · ');
  }

  String _foodLine(List<FoodTrial> trials) {
    if (trials.isEmpty) return 'Henüz besin denenmedi';
    final foods = summarizeFoods(trials, const {});
    final reactions =
        foods.where((f) => f.status == FoodStatus.reaction).length;
    return [
      '${foods.length} besin denendi',
      'son: ${foods.first.name}',
      if (reactions > 0) '$reactions tepki',
    ].join(' · ');
  }

  String _healthLine(HealthEntry e) {
    final loc = MaterialLocalizations.of(context);
    final what = switch (e.kind) {
      HealthKind.fever => e.title,
      HealthKind.medicine => 'İlaç: ${e.title}',
      HealthKind.doctor => 'Doktor: ${e.title}',
    };
    return 'Son: $what · ${loc.formatShortMonthDay(e.time)}';
  }

  String _weightLine(List<MotherWeight> list) {
    if (list.isEmpty) return 'Henüz tartı yok';
    final s = summarizeWeights(list);
    final latest = s.latest ?? s.before!;
    return [
      formatKg(latest.kg),
      if (s.change != null) formatKg(s.change!, signed: true),
    ].join(' · ');
  }

  String _kickLine(KickSession s) {
    final loc = MaterialLocalizations.of(context);
    return 'Son: ${loc.formatShortMonthDay(s.startedAt)} · ${s.count} hareket, '
        '${formatDuration(s.duration)}';
  }

  String _contractionLine(ContractionSession s) {
    final loc = MaterialLocalizations.of(context);
    return [
      s.isActive
          ? 'Şu an sürüyor'
          : 'Son: ${loc.formatShortMonthDay(s.startedAt)}',
      '${s.contractions.length} kasılma',
    ].join(' · ');
  }
}

/// Akış henüz gelmediyse builder null alır (satır özetsiz çizilir).
class _Live<T> extends StatelessWidget {
  final Stream<T>? stream;
  final Widget Function(T? data) builder;
  const _Live({required this.stream, required this.builder});

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
        stream: stream,
        builder: (context, snap) => builder(snap.data),
      );
}

class _RecordRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool showDivider;
  const _RecordRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        ListTile(
          minTileHeight: 60,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(icon),
          title: Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          subtitle: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previous, if (current != null) current],
            ),
            child: Text(
              subtitle ?? ' ',
              key: ValueKey(subtitle),
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant),
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
        if (showDivider) Divider(height: 1, color: scheme.outlineVariant),
      ],
    );
  }
}

/// Henüz yapılmamış kayıt türleri (dokunulamaz, dürüst bilgi).
class _ComingSoon extends StatelessWidget {
  final List<(IconData, String, String?)> items;
  const _ComingSoon({required this.items});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant;
    return SectionCard(title: 'YAKINDA', children: [
      for (final (icon, title, sub) in items)
        Semantics(
          label: '$title, yakında',
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(icon, color: muted),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: muted)),
                      if (sub != null)
                        Text(sub,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ]);
  }
}
