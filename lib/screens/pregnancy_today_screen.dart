import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/birth_prep.dart';
import '../models/family.dart';
import '../models/pregnancy.dart';
import '../models/prenatal_schedule.dart';
import '../providers/baby_provider.dart';
import '../providers/family_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/baby_switcher.dart';
import '../widgets/stagger_in.dart';
import '../theme/baby_palette.dart';
import 'add_baby_screen.dart';
import 'birth_plan_screen.dart';
import 'birth_record_screen.dart';
import 'hospital_bag_screen.dart';
import 'invite_screen.dart';
import 'contraction_timer_screen.dart';
import 'kick_counter_screen.dart';

/// Tasarımdaki "Gebelik · Bugün": hafta halkası, kalan gün, yaklaşan kontrol.
///
/// Bebeğin haftalık boyu/kilosu bilinçli olarak yok: WHO fetal büyüme
/// tablosu doğrulanana kadar sayı gösterilmez (CLAUDE.md: uydurma bilgi yok).
class PregnancyTodayScreen extends StatelessWidget {
  final Baby baby;
  const PregnancyTodayScreen({super.key, required this.baby});

  @override
  Widget build(BuildContext context) {
    final ga = baby.gestationalAge()!;
    final due = baby.dueDate!;
    final daysLeft = baby.daysUntilDue()!;
    final upcoming = upcomingPrenatal(ga);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final cards = <Widget>[
      _Header(baby: baby, ga: ga),
      _RingCard(ga: ga, daysLeft: daysLeft, dueDate: due),
      _QuickActions(baby: baby),
      for (final item in upcoming)
        _PrenatalCard(item: item, ga: ga, dueDate: due),
      if (upcoming.isEmpty)
        _InfoCard(
          icon: Icons.local_hospital_outlined,
          text: daysLeft >= 0
              ? 'Rehberdeki son kontrol dönemi geçti. Doğum yaklaşıyor; '
                  'hekiminizin önerdiği kontrollere devam edin.'
              : 'Tahmini doğum tarihi geçti. Hekiminizle görüşün ve doğum '
                  'olduysa bebeği "Doğdu" olarak güncelleyin.',
        ),
      _BirthPrepCard(baby: baby),
      Padding(
        padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
        child: Text(
          'Kontrol haftaları: $kPrenatalScheduleSource. '
          'Riskli gebelikte hekiminiz farklı bir takvim önerebilir.',
          style: text.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            for (var i = 0; i < cards.length; i++)
              StaggerIn(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: cards[i],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Baby baby;
  final GestationalAge ga;
  const _Header({required this.baby, required this.ga});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Günaydın';
    if (h < 18) return 'İyi günler';
    return 'İyi akşamlar';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final family = context.watch<FamilyProvider>().family;
    final members = family?.members.values.toList() ?? const <FamilyMember>[];

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                baby.name.trim().isEmpty
                    ? _greeting()
                    : '${_greeting()} · ${baby.name}',
                style: text.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Semantics(
                header: true,
                child: Text(
                  ga.totalDays < 0
                      ? 'Tarihleri kontrol edin'
                      : '${ga.weeks}. hafta, ${ga.days}. gün',
                  style: text.headlineSmall?.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (context.watch<BabyProvider>().babies.length > 1)
          IconButton(
            tooltip: 'Bebek seç',
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: () => showBabyPicker(context, baby),
          ),
        _MemberStack(members: members),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Bebeği düzenle',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => AddBabyScreen(baby: baby)),
          ),
        ),
      ],
    );
  }
}

/// Üye baş harfleri üst üste + eş yoksa kesikli "davet et" düğmesi.
class _MemberStack extends StatelessWidget {
  final List<FamilyMember> members;
  const _MemberStack({required this.members});

  @override
  Widget build(BuildContext context) {
    final baby = context.baby;
    final ground = Theme.of(context).scaffoldBackgroundColor;
    final avatars = <Widget>[
      for (final m in members.take(3))
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: m.role == ParentRole.anne ? baby.tint : AppColors.sageTint,
            border: Border.all(color: ground, width: 2),
          ),
          child: Text(
            (m.displayName.isEmpty ? m.role.label : m.displayName)
                .characters
                .first
                .toUpperCase(),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: m.role == ParentRole.anne ? baby.deep : AppColors.sage,
            ),
          ),
        ),
      if (members.length < 2)
        Semantics(
          button: true,
          label: 'Eşini davet et',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const InviteScreen()),
            ),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).colorScheme.surface,
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                  width: 2,
                ),
              ),
              child: Icon(Icons.add_rounded,
                  size: 20,
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        ),
    ];

    return SizedBox(
      height: 44,
      width: avatars.isEmpty ? 0 : 44 + (avatars.length - 1) * 30.0,
      child: Stack(
        children: [
          for (var i = 0; i < avatars.length; i++)
            Positioned(left: i * 30.0, top: 2, child: avatars[i]),
        ],
      ),
    );
  }
}

class _RingCard extends StatelessWidget {
  final GestationalAge ga;
  final int daysLeft;
  final DateTime dueDate;
  const _RingCard({
    required this.ga,
    required this.daysLeft,
    required this.dueDate,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final baby = context.baby;
    final dueText = MaterialLocalizations.of(context).formatFullDate(dueDate);

    return _Card(
      radius: 28,
      child: Row(
        children: [
          Semantics(
            label: '40 haftanın ${ga.weeks.clamp(0, 42)}. haftası',
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ga.progress),
              duration: AppMotion.slow,
              curve: AppMotion.curve,
              builder: (context, p, _) => CustomPaint(
                size: const Size.square(132),
                painter: _RingPainter(
                  progress: p,
                  track: AppColors.track,
                  color: baby.accent,
                  center: baby.tint,
                ),
                child: SizedBox.square(
                  dimension: 132,
                  child: Icon(Icons.child_friendly_outlined,
                      size: 40, color: baby.deep),
                ),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.sageTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${ga.trimester}. trimester',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.sage,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  daysLeft >= 0 ? '$daysLeft' : '${-daysLeft}',
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${daysLeft >= 0 ? 'gün kaldı' : 'gün geçti'}\n'
                  'Tahmini doğum: $dueText',
                  style: text.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color track, color, center;
  _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
    required this.center,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final c = size.center(Offset.zero);
    final r = size.width / 2 - stroke / 2 - 4;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, base..color = track);
    if (progress > 0) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2,
          2 * math.pi * progress, false, base..color = color);
    }
    canvas.drawCircle(c, r - stroke - 6, Paint()..color = center);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.center != center;
}

/// Adaçayı tonlu "yaklaşan kontrol / test" kartı.
class _PrenatalCard extends StatelessWidget {
  final PrenatalItem item;
  final GestationalAge ga;
  final DateTime dueDate;
  const _PrenatalCard({
    required this.item,
    required this.ga,
    required this.dueDate,
  });

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final active = item.isActive(ga);
    final daysAway = item.startDay - ga.totalDays;
    // 3 haftadan yakınsa gün, değilse yuvarlanmış hafta ("23 gün" ≠ "4 hafta").
    final away = daysAway < 21
        ? '$daysAway gün sonra'
        : '${(daysAway / 7).round()} hafta sonra';
    final when = active
        ? 'Şu an bu dönemdesiniz · ${loc.formatShortMonthDay(item.endDate(dueDate))} tarihine kadar'
        : '$away · ${loc.formatShortMonthDay(item.startDate(dueDate))}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.sageTint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.sage,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              item.kind == PrenatalItemKind.visit
                  ? Icons.calendar_month_outlined
                  : Icons.science_outlined,
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.sageInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.weekLabel} · $when',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.sageInkSoft,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoCard({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => _Card(
        radius: 20,
        child: Row(
          children: [
            Icon(icon, color: context.baby.deep),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(height: 1.45)),
            ),
          ],
        ),
      );
}

class _Card extends StatelessWidget {
  final Widget child;
  final double radius;
  const _Card({required this.child, this.radius = 24});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0F26222E), blurRadius: 2, offset: Offset(0, 1)),
            BoxShadow(
                color: Color(0x0D26222E), blurRadius: 24, offset: Offset(0, 8)),
          ],
        ),
        child: child,
      );
}

/// Hızlı erişim (tasarımda Tekme / Kasılma / Kilo / Not). Yalnızca hazır
/// olanlar gösterilir; çalışmayan düğme konmaz.
class _QuickActions extends StatelessWidget {
  final Baby baby;
  const _QuickActions({required this.baby});

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final items = [
      (
        Icons.touch_app_outlined,
        'Tekme',
        () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => KickCounterScreen(baby: baby))),
      ),
      (
        Icons.timer_outlined,
        'Kasılma',
        () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ContractionTimerScreen(baby: baby))),
      ),
    ];
    return Row(
      children: [
        for (final (icon, label, onTap) in items)
          Expanded(
            child: Semantics(
              button: true,
              label: label,
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: palette.button,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(icon, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(label,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        // Kasılma / Kilo / Not gelince yer tutsun diye 4 sütun.
        for (var i = items.length; i < 4; i++) const Spacer(),
      ],
    );
  }
}

/// Doğuma hazırlık: hastane çantası, doğum planı, "bebek doğdu".
class _BirthPrepCard extends StatefulWidget {
  final Baby baby;
  const _BirthPrepCard({required this.baby});

  @override
  State<_BirthPrepCard> createState() => _BirthPrepCardState();
}

class _BirthPrepCardState extends State<_BirthPrepCard> {
  late final Stream<List<BagItem>> _bag;
  late final Stream<(BirthPlan, bool)> _plan;

  @override
  void initState() {
    super.initState();
    final p = context.read<BabyProvider>();
    _bag = p.bagItems(widget.baby.id);
    _plan = p.birthPlan(widget.baby.id);
  }

  void _open(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    Widget row({
      required IconData icon,
      required String title,
      required Widget subtitle,
      required VoidCallback onTap,
    }) =>
        ListTile(
          minTileHeight: 60,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(icon, color: palette.deep),
          title: Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          subtitle: subtitle,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        );

    return _Card(
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DOĞUMA HAZIRLIK',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          row(
            icon: Icons.luggage_outlined,
            title: 'Hastane çantası',
            subtitle: StreamBuilder<List<BagItem>>(
              stream: _bag,
              builder: (_, s) {
                final items = s.data;
                if (items == null) return const Text('…');
                if (items.isEmpty) return const Text('Liste oluştur');
                final done = items.where((i) => i.checked).length;
                return Text('$done / ${items.length} hazır');
              },
            ),
            onTap: () => _open(HospitalBagScreen(baby: widget.baby)),
          ),
          row(
            icon: Icons.assignment_outlined,
            title: 'Doğum planı',
            subtitle: StreamBuilder<(BirthPlan, bool)>(
              stream: _plan,
              builder: (_, s) {
                final plan = s.data?.$1;
                if (plan == null) return const Text('…');
                return Text(plan.isEmpty
                    ? 'Tercihlerini not et'
                    : plan.hospital.isEmpty
                        ? 'Kaydedildi'
                        : plan.hospital);
              },
            ),
            onTap: () => _open(BirthPlanScreen(baby: widget.baby)),
          ),
          row(
            icon: Icons.child_care_outlined,
            title: 'Bebek doğdu',
            subtitle: const Text('Doğum bilgilerini gir, takibe geç'),
            onTap: () => _open(BirthRecordScreen(baby: widget.baby)),
          ),
        ],
      ),
    );
  }
}
