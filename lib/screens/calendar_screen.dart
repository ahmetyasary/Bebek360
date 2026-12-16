import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/prenatal_schedule.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';

/// Takvim sekmesi. Şimdilik gebelik kontrol ve tarama takvimi
/// (Sağlık Bakanlığı rehberi); randevu ekleme ve doğum sonrası takvim
/// (aşılar, yol haritası 8) sonra gelecek.
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final baby = context.watch<BabyProvider>().selectedBaby;
    return Scaffold(
      appBar: AppBar(title: const Text('Takvim')),
      body: baby != null && baby.isExpected && baby.dueDate != null
          ? _PrenatalTimeline(baby: baby)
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
              'Takvim gebelik döneminde kontrol ve test haftalarını gösterir. '
              'Doğum sonrası aşı takvimi yakında eklenecek.',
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
