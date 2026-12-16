import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/mother_weight.dart';
import '../models/pregnancy.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';
import '../widgets/date_time_button.dart';
import 'baby_today_screen.dart' show RoleChip;

/// Gebelikte anne kilo takibi: gebelik öncesine göre değişim, haftalara göre
/// grafik, tartı listesi. Hedef/norm göstermez (models/mother_weight.dart).
class MotherWeightScreen extends StatefulWidget {
  final Baby baby;
  const MotherWeightScreen({super.key, required this.baby});

  @override
  State<MotherWeightScreen> createState() => _MotherWeightScreenState();
}

class _MotherWeightScreenState extends State<MotherWeightScreen> {
  late final Stream<List<MotherWeight>> _log =
      context.read<BabyProvider>().motherWeights(widget.baby.id);

  Future<void> _delete(MotherWeight w) async {
    final loc = MaterialLocalizations.of(context);
    final ok = await confirmDelete(context, 'Tartı silinsin mi?',
        '${formatKg(w.kg)}, ${loc.formatMediumDate(w.date)}');
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    context
        .read<BabyProvider>()
        .deleteMotherWeight(widget.baby.id, w.id)
        .catchError((Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Silinemedi. Bağlantını kontrol et.'))));
  }

  void _add({bool before = false}) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => _AddWeightSheet(baby: widget.baby, before: before),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final due = widget.baby.dueDate;
    return Scaffold(
      appBar: AppBar(title: const Text('Anne kilo takibi')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: context.baby.button,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        onPressed: _add,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tartı ekle',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      ),
      body: StreamBuilder<List<MotherWeight>>(
        stream: _log,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Tartılar yüklenemedi'));
          }
          final all = snap.data;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final sum = summarizeWeights(all);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              _SummaryCard(
                  summary: sum,
                  due: due,
                  onAddBefore: () => _add(before: true)),
              const SizedBox(height: 14),
              if (due != null && all.isNotEmpty)
                Container(
                  height: 240,
                  padding: const EdgeInsets.fromLTRB(4, 16, 16, 8),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: _WeightChart(entries: all, due: due, summary: sum),
                ),
              if (all.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TARTILAR',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: AppColors.muted)),
                      for (final w in all.reversed)
                        _WeightRow(
                          key: ValueKey(w.id),
                          entry: w,
                          due: due,
                          onDelete: () => _delete(w),
                        ),
                    ],
                  ),
                ),
              ],
              const FootNote(
                  'Gebelikte alınması gereken kilo kişiye göre değişir '
                  '(gebelik öncesi kilo ve boy, ikiz gebelik vb.). Uygulama '
                  'hedef göstermez; kendi hedefini doktorunla konuş.'),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final WeightSummary summary;
  final DateTime? due;
  final VoidCallback onAddBefore;
  const _SummaryCard(
      {required this.summary, required this.due, required this.onAddBefore});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final latest = summary.latest;
    final change = summary.change;
    final week = latest == null || due == null
        ? null
        : GestationalAge.fromDueDate(due!, on: latest.date).weeks;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Son tartı',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: AppMotion.medium,
            child: Text(
              latest == null ? '—' : formatKg(latest.kg),
              key: ValueKey(latest?.id),
              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
            ),
          ),
          Text(
              latest == null
                  ? 'Henüz tartı yok'
                  : week == null
                      ? ''
                      : '$week. hafta',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          if (change != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: palette.tint,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                  '${formatKg(change, signed: true)} gebelik öncesine göre',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: palette.deep)),
            )
          else if (summary.before == null)
            TextButton.icon(
              style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44), padding: EdgeInsets.zero),
              onPressed: onAddBefore,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Gebelik öncesi kilonu ekle'),
            )
          else
            Text('Gebelik öncesi: ${formatKg(summary.before!.kg)}',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _WeightChart extends StatelessWidget {
  final List<MotherWeight> entries;
  final DateTime due;
  final WeightSummary summary;
  const _WeightChart(
      {required this.entries, required this.due, required this.summary});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final points = <FlSpot>[
      if (summary.before != null) FlSpot(0, summary.before!.kg),
      for (final e in entries)
        if (!e.beforePregnancy)
          if (pregnancyWeekAt(due, e.date) case final w?) FlSpot(w, e.kg),
    ]..sort((a, b) => a.x.compareTo(b.x));
    if (points.isEmpty) {
      return const Center(child: Text('Grafik için tartı ekle'));
    }
    final ys = points.map((p) => p.y);
    final minY = (ys.reduce(math.min) - 2).floorToDouble();
    final maxY = (ys.reduce(math.max) + 2).ceilToDouble();
    final maxX = math.max(42.0, points.last.x.ceilToDouble());
    final label = TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: scheme.onSurfaceVariant);

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: scheme.outlineVariant, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: math.max(1, ((maxY - minY) / 4).ceilToDouble()),
              getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                  ? const SizedBox.shrink()
                  : Text(v.toStringAsFixed(0), style: label),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 6,
              getTitlesWidget: (v, meta) =>
                  Text(v == 0 ? 'Önce' : '${v.toInt()}. hf', style: label),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                    '${formatKg(s.y)}\n${s.x == 0 ? 'gebelik öncesi' : '${s.x.floor()}. hafta'}',
                    const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: points,
            color: palette.accent,
            barWidth: 3,
            isCurved: false,
            dotData: FlDotData(
              getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                radius: 4,
                color: palette.accent,
                strokeWidth: 2,
                strokeColor: scheme.surface,
              ),
            ),
          ),
        ],
      ),
      duration: AppMotion.slow,
      curve: AppMotion.curve,
    );
  }
}

class _WeightRow extends StatelessWidget {
  final MotherWeight entry;
  final DateTime? due;
  final VoidCallback onDelete;
  const _WeightRow(
      {super.key,
      required this.entry,
      required this.due,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final loc = MaterialLocalizations.of(context);
    final week = due == null || entry.beforePregnancy
        ? null
        : pregnancyWeekAt(due!, entry.date)?.floor();
    final sub = entry.beforePregnancy
        ? 'Gebelik öncesi'
        : [
            loc.formatMediumDate(entry.date),
            if (week != null) '$week. hafta',
          ].join(' · ');
    return Dismissible(
      key: ValueKey('w-${entry.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        onDelete();
        return false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 12),
        child: Icon(Icons.delete_outline_rounded, color: scheme.error),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(formatKg(entry.kg),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                    Text(sub,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (entry.createdByRole != null)
                RoleChip(role: entry.createdByRole!),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddWeightSheet extends StatefulWidget {
  final Baby baby;
  final bool before;
  const _AddWeightSheet({required this.baby, required this.before});

  @override
  State<_AddWeightSheet> createState() => _AddWeightSheetState();
}

class _AddWeightSheetState extends State<_AddWeightSheet> {
  final _form = GlobalKey<FormState>();
  final _kg = TextEditingController();
  late bool _before = widget.before;
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _kg.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    final due = widget.baby.dueDate;
    // Gebelik öncesi tartının tarihi son adet tarihidir (grafikte 0. hafta).
    final date = _before && due != null ? lastPeriodFromDueDate(due) : _date;
    final messenger = ScaffoldMessenger.of(context);
    context
        .read<BabyProvider>()
        .logMotherWeight(
            widget.baby.id,
            MotherWeight(
              id: '',
              date: date,
              kg: parseMotherKg(_kg.text)!,
              beforePregnancy: _before,
            ))
        .catchError((Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Kaydedilemedi. Bağlantını kontrol et.'))));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final due = widget.baby.dueDate;
    final first = due == null
        ? DateTime(2000)
        : lastPeriodFromDueDate(due).subtract(const Duration(days: 30));
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetTitle('Tartı ekle'),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _before,
                title: const Text('Gebelik öncesi kilom',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                subtitle: const Text('Değişim buna göre hesaplanır',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                onChanged: (v) => setState(() => _before = v),
              ),
              AnimatedSize(
                duration: AppMotion.medium,
                curve: AppMotion.curve,
                child: _before
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: DateTimeButton(
                          value: _date,
                          firstDate: first,
                          withTime: false,
                          onChanged: (d) => setState(() => _date = d),
                        ),
                      ),
              ),
              TextFormField(
                controller: _kg,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Kilo', suffixText: 'kg'),
                validator: (v) => v == null || parseMotherKg(v) == null
                    ? '30–250 arasında bir değer girin'
                    : null,
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.button,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  shape: const StadiumBorder(),
                ),
                onPressed: _save,
                child: const Text('Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
