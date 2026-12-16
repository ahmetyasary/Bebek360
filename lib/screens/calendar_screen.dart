import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/food_trial.dart';
import '../models/health_log.dart';
import '../models/prenatal_schedule.dart';
import '../models/vaccine_schedule.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';

/// Takvim sekmesi. Gebelikte kontrol ve tarama takvimi (SB rehberi);
/// doğumdan sonra yaklaşan aşılar, doktor ziyaretleri ve ek gıda günlüğü.
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final baby = context.watch<BabyProvider>().selectedBaby;
    return Scaffold(
      appBar: AppBar(title: const Text('Takvim')),
      body: baby == null
          ? const _Empty()
          : baby.isExpected
              ? baby.dueDate != null
                  ? _PrenatalTimeline(baby: baby)
                  : const _Empty()
              : baby.birthDate != null
                  ? _BabyCalendar(key: ValueKey(baby.id), baby: baby)
                  : const _Empty(),
    );
  }
}

class _PrenatalTimeline extends StatelessWidget {
  final Baby baby;
  const _PrenatalTimeline({required this.baby});

  @override
  Widget build(BuildContext context) {
    final ga = baby.gestationalAge()!;
    final due = baby.dueDate!;
    final loc = MaterialLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;

    Widget header(String label) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
          child: Text(
            label,
            style: text.titleSmall
                ?.copyWith(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        );

    Widget tile(PrenatalItem item) {
      final past = item.isPast(ga);
      final active = item.isActive(ga);
      final range =
          '${loc.formatShortMonthDay(item.startDate(due))} – ${loc.formatShortMonthDay(item.endDate(due))}';
      final Color iconColor = active
          ? palette.deep
          : past
              ? scheme.onSurfaceVariant
              : AppColors.sage;
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          minTileHeight: 64,
          leading: Icon(
            item.kind == PrenatalItemKind.visit
                ? Icons.calendar_month_outlined
                : Icons.science_outlined,
            color: iconColor,
          ),
          title: Text(item.title,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(
            '${item.weekLabel} · $range\n${item.note}',
            style: const TextStyle(height: 1.4),
          ),
          isThreeLine: true,
          trailing: active
              ? _Chip(label: 'Şimdi', color: palette.deep, bg: palette.tint)
              : past
                  // Soluk opaklık yerine etiket: metin kontrastı 4.5:1 kalsın.
                  ? const _Chip(
                      label: 'Geçti',
                      color: AppColors.muted,
                      bg: AppColors.track)
                  : null,
        ),
      );
    }

    // Önce şimdiki/yaklaşanlar; geçmiş dönemler altta.
    final open = kPrenatalSchedule.where((i) => !i.isPast(ga)).toList();
    final past = kPrenatalSchedule.where((i) => i.isPast(ga)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (open.isNotEmpty) ...[
          header('Yaklaşan kontroller ve testler'),
          for (final item in open) tile(item),
        ],
        if (past.isNotEmpty) ...[
          header('Geçenler'),
          for (final item in past) tile(item),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            'Kaynak: $kPrenatalScheduleSource. Düşük riskli gebelikte en az 4 '
            'kontrol önerilir; riskli gebelikte hekiminiz takvimi değiştirebilir. '
            'Tarihler tahmini doğum tarihine göre hesaplanır.',
            style: text.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.45,
                color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color, bg;
  const _Chip({required this.label, required this.color, required this.bg});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(label,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: color)),
      );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_note_outlined, size: 48, color: context.baby.deep),
            const SizedBox(height: 16),
            Text(
              'Takvim gebelikte kontrol ve test haftalarını, doğumdan sonra '
              'aşıları, doktor ziyaretlerini ve ek gıda günlüğünü gösterir.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(height: 1.45, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Doğum sonrası takvim: üç canlı kaynak (aşı dozları, sağlık, ek gıda).
class _BabyCalendar extends StatefulWidget {
  final Baby baby;
  const _BabyCalendar({super.key, required this.baby});

  @override
  State<_BabyCalendar> createState() => _BabyCalendarState();
}

class _BabyCalendarState extends State<_BabyCalendar> {
  late final Stream<Map<String, DoseRecord>> _doses;
  late final Stream<List<HealthEntry>> _health;
  late final Stream<List<FoodTrial>> _food;

  @override
  void initState() {
    super.initState();
    final p = context.read<BabyProvider>();
    final id = widget.baby.id;
    _doses = p.doseRecords(id);
    _health = p.healthLog(id);
    _food = p.foodTrials(id);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, DoseRecord>>(
      stream: _doses,
      builder: (context, doses) => StreamBuilder<List<HealthEntry>>(
        stream: _health,
        builder: (context, health) => StreamBuilder<List<FoodTrial>>(
          stream: _food,
          builder: (context, food) {
            if (!doses.hasData || !health.hasData || !food.hasData) {
              if (doses.hasError || health.hasError || food.hasError) {
                return const Center(child: Text('Takvim yüklenemedi'));
              }
              return const Center(child: CircularProgressIndicator());
            }
            return _content(context, doses.data!, health.data!, food.data!);
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Map<String, DoseRecord> records,
      List<HealthEntry> health, List<FoodTrial> food) {
    final loc = MaterialLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final birth = widget.baby.birthDate!;
    final now = DateTime.now();

    // Yapılmamış dozlar, tarihe göre; gecikenler ve sıradaki 4 doz.
    final open = [
      for (final d in kVaccineSchedule)
        if (!records.containsKey(d.id)) d
    ]..sort((a, b) => a.dueDate(birth).compareTo(b.dueDate(birth)));
    final overdue = open
        .where((d) => doseStatus(d, birth, null, now) == DoseStatus.overdue)
        .toList();
    final upcoming = [
      ...overdue,
      ...open.where((d) => !overdue.contains(d)).take(4),
    ];
    final visits =
        health.where((e) => e.kind == HealthKind.doctor).take(5).toList();
    final days = foodCalendar(food).take(30).toList();

    Widget header(String label) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
          child: Text(label,
              style: text.titleSmall
                  ?.copyWith(fontSize: 15, fontWeight: FontWeight.w800)),
        );

    Widget card(List<Widget> rows) => Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(children: rows),
          ),
        );

    Widget row(IconData icon, Color color, String title, String subtitle,
            {Widget? trailing}) =>
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      if (subtitle.isNotEmpty)
                        Text(subtitle,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                height: 1.4,
                                color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
          ),
        );

    String dayLabel(DateTime d) {
      final today = DateTime(now.year, now.month, now.day);
      final diff = today.difference(d).inDays;
      if (diff == 0) return 'Bugün';
      if (diff == 1) return 'Dün';
      return loc.formatMediumDate(d);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        header('Aşılar'),
        if (upcoming.isEmpty)
          card([
            row(Icons.check_circle_outline_rounded, AppColors.sage,
                'Takvimdeki tüm dozlar yapıldı', ''),
          ])
        else
          card([
            for (final d in upcoming)
              row(
                Icons.vaccines_outlined,
                overdue.contains(d) ? scheme.error : palette.deep,
                '${d.vaccine.code} · ${d.dose}',
                '${d.ageLabel} · ${loc.formatMediumDate(d.dueDate(birth))}',
                trailing: overdue.contains(d)
                    ? _Chip(
                        label: 'Tarihi geçti',
                        color: scheme.onErrorContainer,
                        bg: scheme.errorContainer)
                    : null,
              ),
          ]),
        if (visits.isNotEmpty) ...[
          header('Doktor ziyaretleri'),
          card([
            for (final v in visits)
              row(Icons.medical_services_outlined, palette.deep,
                  loc.formatMediumDate(v.time), v.detail),
          ]),
        ],
        header('Ek gıda günlüğü'),
        if (days.isEmpty)
          card([
            row(Icons.restaurant_outlined, scheme.onSurfaceVariant,
                'Henüz besin denenmedi', 'Kayıtlar › Ek gıda ve alerji'),
          ])
        else
          for (final day in days)
            card([
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(dayLabel(day.day),
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: palette.deep)),
                ),
              ),
              for (final i in day.items)
                row(
                  i.trial.hasReaction
                      ? Icons.error_outline_rounded
                      : Icons.restaurant_outlined,
                  i.trial.hasReaction ? scheme.error : AppColors.sage,
                  '${foodDisplayName(i.trial.food)} · ${i.dayNo}. gün',
                  [
                    TimeOfDay.fromDateTime(i.trial.time).format(context),
                    if (i.trial.signsLine.isNotEmpty) i.trial.signsLine,
                  ].join(' · '),
                ),
            ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            'Aşı tarihleri: $kVaccineScheduleSource. Uygulama değerlendirme '
            'yapmaz; yalnızca girilen kayıtları gösterir.',
            style: text.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.45,
                color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
