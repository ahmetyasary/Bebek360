import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/daily_log.dart';
import '../models/log_stats.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';

/// Son 7 / 14 / 30 günün beslenme, bez ve uyku toplamları (canlı).
/// Değerlendirme ya da norm yok; yalnızca girilen kayıtların özeti.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  Stream<DayLog>? _log;
  String? _babyId;
  int _days = 7;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<BabyProvider>().selectedBaby?.id;
    if (id != _babyId) {
      _babyId = id;
      _log = id == null
          ? null
          : context
              .read<BabyProvider>()
              .dayLog(id, window: const Duration(days: 31));
    }
  }

  @override
  Widget build(BuildContext context) {
    final baby = context.watch<BabyProvider>().selectedBaby;
    final stream = _log;
    final scheme = Theme.of(context).colorScheme;
    if (baby == null || stream == null) {
      return const Center(child: Text('Önce bebek ekleyin'));
    }
    if (baby.status != BabyStatus.born) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('İstatistikler doğumdan sonraki kayıtlarla oluşur.',
              textAlign: TextAlign.center),
        ),
      );
    }

    return StreamBuilder<DayLog>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('Kayıtlar yüklenemedi'));
        }
        final log = snap.data;
        if (log == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final stats =
            dailyStats(log, DateTime.now(), _days, birth: baby.birthDate);
        final avg = dailyAverage(stats);
        final palette = context.baby;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final sage = dark ? AppColors.sageTint : AppColors.sage;

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 7, label: Text('7 gün')),
                ButtonSegment(value: 14, label: Text('14 gün')),
                ButtonSegment(value: 30, label: Text('30 gün')),
              ],
              selected: {_days},
              onSelectionChanged: (s) => setState(() => _days = s.first),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _AvgCard(
                  label: 'Beslenme',
                  value: avg == null ? '–' : _one(avg.feeds),
                  unit: 'kez / gün',
                ),
                const SizedBox(width: 10),
                _AvgCard(
                  label: 'Bez',
                  value: avg == null ? '–' : _one(avg.diapers),
                  unit: 'adet / gün',
                ),
                const SizedBox(width: 10),
                _AvgCard(
                  label: 'Uyku',
                  value: avg == null ? '–' : _hours(avg.sleep),
                  unit: 'saat / gün',
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                avg == null
                    ? 'Ortalama için en az bir tam gün gerekir.'
                    : 'Ortalamalar bugünü (yarım gün) saymaz. Yalnızca '
                        'girilen kayıtları gösterir.',
                style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 14),
            _ChartCard(
              title: 'Beslenme',
              subtitle: 'Günlük kez',
              stats: stats,
              color: palette.accent,
              value: (s) => s.feeds.toDouble(),
              label: (v) => '${v.round()} kez',
            ),
            _ChartCard(
              title: 'Bez',
              subtitle: 'Günlük adet',
              stats: stats,
              color: palette.accent,
              value: (s) => s.diapers.toDouble(),
              label: (v) => '${v.round()} bez',
            ),
            _ChartCard(
              title: 'Uyku',
              subtitle: 'Günlük saat (gece yarısını geçen uyku bölünür)',
              stats: stats,
              color: sage,
              value: (s) => s.sleep.inMinutes / 60,
              label: (v) => formatDuration(Duration(minutes: (v * 60).round())),
            ),
          ],
        );
      },
    );
  }

  static String _one(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
  static String _hours(Duration d) => _one(d.inMinutes / 60);
}

class _AvgCard extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  const _AvgCard(
      {required this.label, required this.value, required this.unit});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted)),
            const SizedBox(height: 2),
            Text(value,
                style:
                    const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            Text(unit,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<DayStats> stats;
  final Color color;
  final double Function(DayStats) value;
  final String Function(double) label;
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.stats,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final values = [for (final s in stats) value(s)];
    final maxV = values.isEmpty ? 0.0 : values.reduce(math.max);
    // Eksen: tam sayı adımlar (en çok ~4 çizgi), üst sınır adımın katı.
    final interval = math.max(1, (maxV / 4).ceil()).toDouble();
    final top = maxV <= 0 ? 4.0 : ((maxV / interval).floor() + 1) * interval;
    final step = stats.length <= 7
        ? 1
        : stats.length <= 14
            ? 2
            : 5;
    final barWidth = stats.length <= 7
        ? 18.0
        : stats.length <= 14
            ? 12.0
            : 6.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                maxY: top,
                minY: 0,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: interval,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: scheme.outlineVariant, strokeWidth: 0.6),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: interval,
                      getTitlesWidget: (v, meta) => v == meta.max
                          ? const SizedBox.shrink()
                          : Text(v.toStringAsFixed(0),
                              style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        final fromEnd = stats.length - 1 - i;
                        if (i < 0 || i >= stats.length || fromEnd % step != 0) {
                          return const SizedBox.shrink();
                        }
                        final d = stats[i].day;
                        return Text(
                            fromEnd == 0 ? 'Bugün' : '${d.day}.${d.month}',
                            style: const TextStyle(fontSize: 11));
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, _, rod, __) {
                      final d = stats[group.x].day;
                      return BarTooltipItem(
                        '${d.day}.${d.month}\n${label(rod.toY)}',
                        const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w800),
                      );
                    },
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < values.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: values[i],
                        width: barWidth,
                        color: i == values.length - 1
                            ? color.withValues(alpha: 0.55)
                            : color,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ]),
                ],
              ),
              swapAnimationDuration: AppMotion.medium,
              swapAnimationCurve: AppMotion.curve,
            ),
          ),
        ],
      ),
    );
  }
}
