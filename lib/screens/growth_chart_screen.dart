import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/who_growth.dart';
import '../models/baby.dart';
import '../models/birth_prep.dart' show parseCm;
import '../models/growth.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';
import 'baby_today_screen.dart' show RoleChip;

/// Büyüme: kilo, boy ve baş çevresi ölçümleri WHO persentil eğrileri üstünde.
class GrowthChartScreen extends StatefulWidget {
  const GrowthChartScreen({super.key});

  @override
  State<GrowthChartScreen> createState() => _GrowthChartScreenState();
}

class _GrowthChartScreenState extends State<GrowthChartScreen> {
  Stream<List<Growth>>? _log;
  String? _babyId;
  GrowthMeasure _measure = GrowthMeasure.weight;
  GrowthSex? _sexOverride; // cinsiyet belirtilmediyse grafik için seçim

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<BabyProvider>().selectedBaby?.id;
    if (id != _babyId) {
      _babyId = id;
      _log = id == null ? null : context.read<BabyProvider>().growthLog(id);
    }
  }

  double? _value(Growth g) => switch (_measure) {
        GrowthMeasure.weight => g.weight,
        GrowthMeasure.length => g.height,
        GrowthMeasure.head => g.headCircumference,
      };

  Future<void> _delete(Baby baby, Growth g) async {
    final loc = MaterialLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ölçüm silinsin mi?'),
        content: Text(loc.formatMediumDate(g.date)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    context.read<BabyProvider>().deleteGrowth(baby.id, g.id).catchError(
        (Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Silinemedi. Bağlantını kontrol et.'))));
  }

  @override
  Widget build(BuildContext context) {
    final baby = context.watch<BabyProvider>().selectedBaby;
    final stream = _log;
    final scheme = Theme.of(context).colorScheme;
    if (baby == null || stream == null) {
      return const Center(child: Text('Önce bebek ekleyin'));
    }
    final birth = baby.birthDate;
    if (baby.status == BabyStatus.expected || birth == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Büyüme ölçümleri doğumdan sonra girilir. "Bebek doğdu" '
            'ekranındaki ilk ölçümler buraya otomatik eklenir.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.45),
          ),
        ),
      );
    }

    final sex = _sexOverride ??
        switch (baby.gender) {
          BabyGender.girl => GrowthSex.girl,
          BabyGender.boy => GrowthSex.boy,
          BabyGender.unknown => null,
        };

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: context.baby.button,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _AddGrowthSheet(baby: baby),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ölçüm ekle',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      ),
      body: StreamBuilder<List<Growth>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Ölçümler yüklenemedi'));
          }
          final all = snap.data;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final points = [
            for (final g in all)
              if (_value(g) != null) (g, _value(g)!),
          ];
          final latest = points.isEmpty ? null : points.last;
          final latestAssess = latest == null || sex == null
              ? null
              : assess(_measure, sex, birth, latest.$1.date, latest.$2);

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              SegmentedButton<GrowthMeasure>(
                showSelectedIcon: false,
                segments: [
                  for (final m in GrowthMeasure.values)
                    ButtonSegment(value: m, label: Text(m.label)),
                ],
                selected: {_measure},
                onSelectionChanged: (s) => setState(() => _measure = s.first),
              ),
              if (baby.gender == BabyGender.unknown) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text('WHO eğrileri cinsiyete göre ayrıdır:',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant)),
                    ),
                    SegmentedButton<GrowthSex>(
                      showSelectedIcon: false,
                      emptySelectionAllowed: true,
                      segments: const [
                        ButtonSegment(
                            value: GrowthSex.girl, label: Text('Kız')),
                        ButtonSegment(
                            value: GrowthSex.boy, label: Text('Erkek')),
                      ],
                      selected: {if (sex != null) sex},
                      onSelectionChanged: (s) => setState(
                          () => _sexOverride = s.isEmpty ? null : s.first),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              _LatestCard(
                measure: _measure,
                latest: latest,
                assessment: latestAssess,
                birth: birth,
              ),
              const SizedBox(height: 14),
              Container(
                height: 300,
                padding: const EdgeInsets.fromLTRB(4, 16, 16, 8),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: sex == null
                    ? const Center(
                        child: Text('Grafik için cinsiyet seçin',
                            textAlign: TextAlign.center))
                    : _GrowthChart(
                        measure: _measure,
                        sex: sex,
                        birth: birth,
                        points: [
                          for (final (g, v) in points)
                            (ageInMonths(birth, g.date), v)
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(
                  'Çizgiler: WHO 3., 15., 50. (kalın), 85. ve 97. persentil. '
                  'Persentil, aynı yaş ve cinsiyetteki 100 bebekten kaçının '
                  'bu değerin altında olduğunu gösterir. Değerlendirme için '
                  'hekiminize danışın. Kaynak: $kWhoGrowthSource, 0–24 ay.',
                  style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 16),
              if (all.isNotEmpty)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('ÖLÇÜMLER',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: AppColors.muted)),
                      for (final g in all.reversed)
                        _GrowthRow(
                          key: ValueKey(g.id),
                          growth: g,
                          onDelete: () => _delete(baby, g),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _LatestCard extends StatelessWidget {
  final GrowthMeasure measure;
  final (Growth, double)? latest;
  final GrowthAssessment? assessment;
  final DateTime birth;
  const _LatestCard({
    required this.measure,
    required this.latest,
    required this.assessment,
    required this.birth,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final loc = MaterialLocalizations.of(context);
    final l = latest;
    final a = assessment;
    String fmt(double v) => measure == GrowthMeasure.weight
        ? v.toStringAsFixed(2).replaceAll('.', ',')
        : v.toStringAsFixed(1).replaceAll('.', ',');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: l == null
          ? Text('Henüz ${measure.label.toLowerCase()} ölçümü yok.',
              style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant))
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Son ${measure.label.toLowerCase()}',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant)),
                      Text('${fmt(l.$2)} ${measure.unit}',
                          style: const TextStyle(
                              fontSize: 34, fontWeight: FontWeight.w900)),
                      Text(loc.formatMediumDate(l.$1.date),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (a != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_percentileLabel(a.percentile),
                          style: const TextStyle(
                              fontSize: 26, fontWeight: FontWeight.w900)),
                      Text('WHO persentili',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant)),
                    ],
                  )
                else
                  Text('0–24 ay dışında',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant)),
              ],
            ),
    );
  }
}

String _percentileLabel(double p) {
  if (p < 0.1) return '< P0,1';
  if (p > 99.9) return '> P99,9';
  if (p < 1 || p > 99) return 'P${p.toStringAsFixed(1).replaceAll('.', ',')}';
  return 'P${p.round()}';
}

class _GrowthChart extends StatelessWidget {
  final GrowthMeasure measure;
  final GrowthSex sex;
  final DateTime birth;
  final List<(double, double)> points;
  const _GrowthChart({
    required this.measure,
    required this.sex,
    required this.birth,
    required this.points,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final scheme = Theme.of(context).colorScheme;
    final ageNow = ageInMonths(birth, DateTime.now());
    // Görünen aralık: bugünkü yaşın 3 ay ötesi (en az 6 ay, en çok 24).
    final maxX =
        math.min(kWhoMaxMonth, math.max(6, (ageNow + 3).ceil())).toDouble();

    List<FlSpot> curve(double z) => [
          for (var m = 0.0; m <= maxX + 1e-9; m += 0.5)
            FlSpot(m, whoLms(measure, sex, m)!.valueAt(z)),
        ];

    final curves = [for (final (_, z) in kWhoPercentiles) curve(z)];
    var minY = curves.first.map((s) => s.y).reduce(math.min);
    var maxY = curves.last.map((s) => s.y).reduce(math.max);
    final visible = points.where((p) => p.$1 >= 0 && p.$1 <= maxX);
    for (final p in visible) {
      minY = math.min(minY, p.$2);
      maxY = math.max(maxY, p.$2);
    }
    final pad = (maxY - minY) * 0.06;
    minY = (minY - pad).floorToDouble();
    maxY = (maxY + pad).ceilToDouble();

    final lineColor = scheme.onSurfaceVariant;
    LineChartBarData who(List<FlSpot> spots, int p) => LineChartBarData(
          spots: spots,
          isCurved: true,
          color: lineColor.withValues(alpha: p == 50 ? 0.7 : 0.3),
          barWidth: p == 50 ? 2.5 : 1.2,
          dotData: const FlDotData(show: false),
          dashArray: p == 3 || p == 97 ? [4, 4] : null,
        );

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        clipData: const FlClipData.all(),
        gridData: FlGridData(
          drawVerticalLine: true,
          verticalInterval: maxX <= 12 ? 1 : 3,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: scheme.outlineVariant, strokeWidth: 0.6),
          getDrawingVerticalLine: (_) =>
              FlLine(color: scheme.outlineVariant, strokeWidth: 0.6),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            axisNameWidget: const Text('ay',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            sideTitles: SideTitles(
              showTitles: true,
              interval: maxX <= 12 ? 1 : 3,
              reservedSize: 22,
              getTitlesWidget: (v, meta) => Text(v.toInt().toString(),
                  style: const TextStyle(fontSize: 12)),
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                  ? const SizedBox.shrink()
                  : Text(v.toStringAsFixed(0),
                      style: const TextStyle(fontSize: 12)),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          handleBuiltInTouches: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => [
              for (final s in spots)
                s.barIndex == kWhoPercentiles.length
                    ? LineTooltipItem(
                        '${s.y.toStringAsFixed(measure == GrowthMeasure.weight ? 2 : 1)} ${measure.unit}',
                        const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w800),
                      )
                    : null,
            ],
          ),
        ),
        lineBarsData: [
          for (var i = 0; i < curves.length; i++)
            who(curves[i], kWhoPercentiles[i].$1),
          LineChartBarData(
            spots: [for (final p in visible) FlSpot(p.$1, p.$2)],
            color: palette.accent,
            barWidth: 3,
            dotData: FlDotData(
              getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                radius: 4.5,
                color: palette.accent,
                strokeWidth: 2,
                strokeColor: scheme.surface,
              ),
            ),
          ),
        ],
      ),
      duration: AppMotion.medium,
      curve: AppMotion.curve,
    );
  }
}

class _GrowthRow extends StatelessWidget {
  final Growth growth;
  final VoidCallback onDelete;
  const _GrowthRow({super.key, required this.growth, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final loc = MaterialLocalizations.of(context);
    String n(double? v, int digits, String unit) => v == null
        ? ''
        : '${v.toStringAsFixed(digits).replaceAll('.', ',')} $unit';
    final parts = [
      n(growth.weight, 2, 'kg'),
      n(growth.height, 1, 'cm boy'),
      n(growth.headCircumference, 1, 'cm baş'),
    ].where((s) => s.isNotEmpty).join(' · ');

    return Dismissible(
      key: ValueKey('g-${growth.id}'),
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
                    Text(
                        growth.atBirth
                            ? '${loc.formatMediumDate(growth.date)} · doğumda'
                            : loc.formatMediumDate(growth.date),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                    Text(parts,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (growth.createdByRole != null)
                RoleChip(role: growth.createdByRole!),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddGrowthSheet extends StatefulWidget {
  final Baby baby;
  const _AddGrowthSheet({required this.baby});

  @override
  State<_AddGrowthSheet> createState() => _AddGrowthSheetState();
}

class _AddGrowthSheetState extends State<_AddGrowthSheet> {
  final _form = GlobalKey<FormState>();
  final _weight = TextEditingController();
  final _length = TextEditingController();
  final _head = TextEditingController();
  DateTime _date = DateTime.now();

  /// 0–24 ay için makul aralıklar; 100'den büyük kilo gram kabul edilir.
  static double? _kg(String s) {
    final v = double.tryParse(s.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) return null;
    final kg = v > 100 ? v / 1000 : v;
    return (kg >= 0.3 && kg <= 30) ? kg : null;
  }

  static double? _len(String s) => parseCm(s, min: 40, max: 125);
  static double? _hc(String s) => parseCm(s, min: 25, max: 56);

  @override
  void dispose() {
    _weight.dispose();
    _length.dispose();
    _head.dispose();
    super.dispose();
  }

  String? _check(String? v, double? Function(String) parse) {
    if (v == null || v.trim().isEmpty) return null;
    return parse(v) == null ? 'Geçersiz' : null;
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final w = _kg(_weight.text);
    final l = _len(_length.text);
    final h = _hc(_head.text);
    if (w == null && l == null && h == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('En az bir ölçüm girin')));
      return;
    }
    HapticFeedback.lightImpact();
    final messenger = ScaffoldMessenger.of(context);
    context
        .read<BabyProvider>()
        .logGrowth(widget.baby.id, _date, weight: w, height: l, head: h)
        .catchError((Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Kaydedilemedi. Bağlantını kontrol et.'))));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final palette = context.baby;
    const numKeyboard = TextInputType.numberWithOptions(decimal: true);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ölçüm ekle',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: widget.baby.birthDate!,
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => _date = d);
                },
                icon: const Icon(Icons.event_outlined),
                label: Text(loc.formatMediumDate(_date)),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _weight,
                      keyboardType: numKeyboard,
                      decoration: const InputDecoration(
                          labelText: 'Kilo', suffixText: 'kg'),
                      validator: (v) => _check(v, _kg),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _length,
                      keyboardType: numKeyboard,
                      decoration: const InputDecoration(
                          labelText: 'Boy', suffixText: 'cm'),
                      validator: (v) => _check(v, _len),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _head,
                      keyboardType: numKeyboard,
                      decoration: const InputDecoration(
                          labelText: 'Baş', suffixText: 'cm'),
                      validator: (v) => _check(v, _hc),
                    ),
                  ),
                ],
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
