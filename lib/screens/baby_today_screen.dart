import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/daily_log.dart';
import '../models/diaper.dart';
import '../models/family.dart';
import '../models/feeding.dart';
import '../models/sleep.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';
import '../widgets/baby_switcher.dart';
import '../widgets/stagger_in.dart';
import 'add_baby_screen.dart';

String hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Doğum sonrası "Bugün": özet kartları, çalışan zamanlayıcılar, Anne/Baba
/// etiketli akış ve "Kayıt ekle". Akış canlıdır; eşin kaydı anında görünür.
class BabyTodayScreen extends StatefulWidget {
  final Baby baby;
  const BabyTodayScreen({super.key, required this.baby});

  @override
  State<BabyTodayScreen> createState() => _BabyTodayScreenState();
}

class _BabyTodayScreenState extends State<BabyTodayScreen> {
  late Stream<DayLog> _log;
  Timer? _ticker;
  bool _fastTick = false;

  @override
  void initState() {
    super.initState();
    _log = context.read<BabyProvider>().dayLog(widget.baby.id);
    _setTick(false);
  }

  @override
  void didUpdateWidget(BabyTodayScreen old) {
    super.didUpdateWidget(old);
    if (old.baby.id != widget.baby.id) {
      _log = context.read<BabyProvider>().dayLog(widget.baby.id);
    }
  }

  /// Zamanlayıcı çalışırken saniyede bir, yoksa dakikada bir yenile.
  void _setTick(bool fast) {
    if (_ticker != null && fast == _fastTick) return;
    _fastTick = fast;
    _ticker?.cancel();
    _ticker = Timer.periodic(
      fast ? const Duration(seconds: 1) : const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _run(Future<void> Function(BabyProvider p) action) {
    HapticFeedback.lightImpact();
    final messenger = ScaffoldMessenger.of(context);
    action(context.read<BabyProvider>()).catchError((Object _) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Kaydedilemedi. Bağlantını kontrol et.')));
    });
  }

  Future<void> _confirmDelete(LogEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kayıt silinsin mi?'),
        content: Text('${e.title}, ${hm(e.time)}'),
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
    if (ok == true && mounted) {
      _run((p) => p.deleteLogEntry(widget.baby.id, e));
    }
  }

  void _openAddSheet(DayLog log) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddLogSheet(
        log: log,
        onAction: (a) {
          Navigator.of(context).pop();
          _run((p) => a(p, widget.baby.id));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final baby = widget.baby;
    return StreamBuilder<DayLog>(
      stream: _log,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Kayıtlar yüklenemedi. Bağlantını kontrol et.',
                    textAlign: TextAlign.center),
              ),
            ),
          );
        }
        final log = snap.data;
        if (log == null) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }

        final now = DateTime.now();
        final feeding = log.activeFeeding;
        final sleep = log.activeSleep;
        // Bir zamanlayıcı çalışıyorsa saniye saniye yenile.
        WidgetsBinding.instance.addPostFrameCallback(
            (_) => _setTick(feeding != null || sleep != null));

        final cards = <Widget>[
          _Header(baby: baby),
          _SummaryRow(
              summary: log.summary(now), now: now, sleeping: sleep != null),
          if (feeding != null)
            _FeedingTimerCard(
              feeding: feeding,
              previous: log.previousBreastFeeding,
              now: now,
              onSwitch: () =>
                  _run((p) => p.switchFeedingSide(baby.id, feeding)),
              onStop: () => _run((p) => p.stopFeeding(baby.id, feeding)),
            ),
          if (sleep != null)
            _SleepTimerCard(
              sleep: sleep,
              now: now,
              onStop: () => _run((p) => p.stopSleep(baby.id, sleep)),
            ),
          _FeedCard(
            entries: log.entriesToday(now),
            now: now,
            onDelete: _confirmDelete,
          ),
        ];

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: context.baby.button,
            foregroundColor: Colors.white,
            shape: const StadiumBorder(),
            onPressed: () => _openAddSheet(log),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Kayıt ekle',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                for (var i = 0; i < cards.length; i++)
                  StaggerIn(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: cards[i],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _ageLabel(Baby baby) {
  final b = baby.birthDate;
  if (b == null) return 'Bugün';
  final today = DateTime.now();
  final days = DateTime(today.year, today.month, today.day)
      .difference(DateTime(b.year, b.month, b.day))
      .inDays;
  if (days <= 0) return 'İlk gün · Bugün';
  if (days < 60) return '$days günlük · Bugün';
  var months = (today.year - b.year) * 12 + today.month - b.month;
  if (today.day < b.day) months--;
  if (months < 24) return '$months aylık · Bugün';
  return '${months ~/ 12} yaşında · Bugün';
}

class _Header extends StatelessWidget {
  final Baby baby;
  const _Header({required this.baby});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
              shape: BoxShape.circle, color: AppColors.sageTint),
          child: const Icon(Icons.child_care_outlined,
              color: AppColors.sage, size: 26),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BabySwitcher(
                baby: baby,
                style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3),
              ),
              Text(
                _ageLabel(baby),
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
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

class _SummaryRow extends StatelessWidget {
  final DaySummary summary;
  final DateTime now;
  final bool sleeping;
  const _SummaryRow(
      {required this.summary, required this.now, this.sleeping = false});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Stat(
            label: 'Beslenme',
            value: '${s.feedCount}',
            note: s.lastFeedAt == null
                ? 'kayıt yok'
                : 'son: ${formatAgo(now.difference(s.lastFeedAt!))}',
          ),
          const SizedBox(width: 10),
          _Stat(
            label: 'Bez',
            value: '${s.diaperCount}',
            note: '${s.wet} ıslak · ${s.dirty} kirli',
          ),
          const SizedBox(width: 10),
          _Stat(
            label: 'Uyku',
            value: s.sleepTotal.inMinutes < 60
                ? '${s.sleepTotal.inMinutes} dk'
                : '${s.sleepTotal.inHours} sa',
            note: s.longestSleep == Duration.zero
                ? (sleeping ? 'şu an uyuyor' : 'kayıt yok')
                : 'en uzun: ${formatDuration(s.longestSleep)}',
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String note;
  const _Stat({required this.label, required this.value, required this.note});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: scheme.onSurfaceVariant);
    return Expanded(
      child: Semantics(
        label: '$label: $value, $note',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: muted.copyWith(fontWeight: FontWeight.w700)),
              AnimatedSwitcher(
                duration: AppMotion.medium,
                transitionBuilder: (c, a) =>
                    FadeTransition(opacity: a, child: c),
                child: Text(value,
                    key: ValueKey(value),
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.w900)),
              ),
              Text(note, style: muted, maxLines: 2),
            ],
          ),
        ),
      ),
    );
  }
}

/// Çalışan emzirme: adaçayı kart, taraf değiştir ve durdur.
class _FeedingTimerCard extends StatelessWidget {
  final Feeding feeding;
  final Feeding? previous;
  final DateTime now;
  final VoidCallback onSwitch;
  final VoidCallback onStop;
  const _FeedingTimerCard({
    required this.feeding,
    required this.previous,
    required this.now,
    required this.onSwitch,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    final side = feeding.side;
    final prev = previous;
    const white = Colors.white;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  side == null
                      ? 'Emziriyor'
                      : 'Emziriyor · ${side.label} göğüs',
                  style: const TextStyle(
                      color: white, fontSize: 13, fontWeight: FontWeight.w800),
                ),
                Text(
                  formatClock(feeding.duration(now)),
                  style: const TextStyle(
                    color: white,
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  prev == null
                      ? 'Başladı ${hm(feeding.startTime)}'
                      : 'Önceki: ${prev.side?.label ?? '-'} · '
                          '${formatDuration(prev.duration(now))}',
                  style: const TextStyle(
                      color: white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (side != null) ...[
            _RoundButton(
              tooltip: 'Taraf değiştir',
              onPressed: onSwitch,
              outlined: true,
              child: const Icon(Icons.swap_horiz_rounded, color: white),
            ),
            const SizedBox(width: 10),
          ],
          _RoundButton(
            tooltip: 'Durdur',
            onPressed: onStop,
            child: const Icon(Icons.stop_rounded, color: AppColors.sage),
          ),
        ],
      ),
    );
  }
}

class _SleepTimerCard extends StatelessWidget {
  final Sleep sleep;
  final DateTime now;
  final VoidCallback onStop;
  const _SleepTimerCard(
      {required this.sleep, required this.now, required this.onStop});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.sleep, width: 2),
      ),
      child: Row(
        children: [
          const Icon(Icons.bedtime_outlined, color: AppColors.sleep, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Uyuyor',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                Text(
                  formatClock(sleep.duration(now)),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text('Başladı ${hm(sleep.startTime)}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
          _RoundButton(
            tooltip: 'Uyandı',
            onPressed: onStop,
            fill: AppColors.sleep,
            child: const Icon(Icons.stop_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;
  final bool outlined;
  final Color? fill;
  const _RoundButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.outlined = false,
    this.fill,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: Material(
            color: outlined ? Colors.transparent : (fill ?? Colors.white),
            shape: CircleBorder(
              side: outlined
                  ? BorderSide(
                      color: Colors.white.withValues(alpha: 0.6), width: 2)
                  : BorderSide.none,
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child:
                  SizedBox(width: 52, height: 52, child: Center(child: child)),
            ),
          ),
        ),
      );
}

class _FeedCard extends StatelessWidget {
  final List<LogEntry> entries;
  final DateTime now;
  final ValueChanged<LogEntry> onDelete;
  const _FeedCard(
      {required this.entries, required this.now, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('AKIŞ',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: AppColors.muted)),
          const SizedBox(height: 4),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Bugün henüz kayıt yok. "Kayıt ekle" ile emzirme, biberon, '
                'bez ya da uyku girebilirsin; eşin de anında görür.',
                style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
              ),
            ),
          AnimatedSize(
            duration: AppMotion.medium,
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                for (var i = 0; i < entries.length; i++)
                  LogEntryTile(
                    key: ValueKey(entries[i].id),
                    entry: entries[i],
                    now: now,
                    showDivider: i < entries.length - 1,
                    onDelete: onDelete,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Akış satırı: renk noktası, başlık, saat/süre ve Anne/Baba etiketi.
/// Silmek için sola kaydırılır. Kayıtlar sekmesinde de kullanılır.
class LogEntryTile extends StatelessWidget {
  final LogEntry entry;
  final DateTime now;
  final bool showDivider;
  final ValueChanged<LogEntry> onDelete;
  final bool showDate;
  const LogEntryTile({
    super.key,
    required this.entry,
    required this.now,
    required this.onDelete,
    this.showDivider = true,
    this.showDate = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final dot = switch (entry.kind) {
      LogKind.feeding => palette.accent,
      LogKind.diaper => AppColors.diaper,
      LogKind.sleep => AppColors.sleep,
    };
    final loc = MaterialLocalizations.of(context);
    final detail = entry.detail(now, hm);

    return Dismissible(
      key: ValueKey('dismiss-${entry.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        onDelete(entry);
        return false; // Silme onaydan sonra akıştan gelir.
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 12),
        child: Icon(Icons.delete_outline_rounded, color: scheme.error),
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(bottom: BorderSide(color: scheme.outlineVariant))
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.title,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                  Text(
                    showDate
                        ? '${loc.formatShortMonthDay(entry.time)} · $detail'
                        : detail,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: entry.isActive
                            ? (Theme.of(context).brightness == Brightness.dark
                                ? AppColors.sageTint
                                : AppColors.sage)
                            : scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (entry.by != null) RoleChip(role: entry.by!),
          ],
        ),
      ),
    );
  }
}

class RoleChip extends StatelessWidget {
  final ParentRole role;
  const RoleChip({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final anne = role == ParentRole.anne;
    final palette = context.baby;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: anne ? palette.tint : AppColors.sageTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        role.label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: anne ? palette.deep : AppColors.sage,
        ),
      ),
    );
  }
}

typedef _LogAction = Future<void> Function(BabyProvider p, String babyId);

/// "Kayıt ekle": emzirme (taraf), biberon (ml), bez, uyku.
class _AddLogSheet extends StatefulWidget {
  final DayLog log;
  final ValueChanged<_LogAction> onAction;
  const _AddLogSheet({required this.log, required this.onAction});

  @override
  State<_AddLogSheet> createState() => _AddLogSheetState();
}

class _AddLogSheetState extends State<_AddLogSheet> {
  int _ml = 60;
  DateTime? _at; // null = şimdi

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_at ?? now));
    if (t == null) return;
    var at = DateTime(now.year, now.month, now.day, t.hour, t.minute);
    // Seçilen saat henüz gelmediyse dündür (gece kaydı sabah girilirse).
    if (at.isAfter(now)) at = at.subtract(const Duration(days: 1));
    setState(() => _at = at);
  }

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final feeding = log.activeFeeding;
    final sleep = log.activeSleep;
    final prevSide = log.previousBreastFeeding?.side;
    final palette = context.baby;
    final scheme = Theme.of(context).colorScheme;

    Widget section(String title, Widget child, {String? note}) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                  if (note != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(note,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              child,
            ],
          ),
        );

    Widget pill(String label, VoidCallback? onTap, {IconData? icon}) =>
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: const StadiumBorder(),
            ),
            onPressed: onTap,
            icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
            label: Text(label,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        );

    final atLabel = _at == null ? 'Şimdi' : hm(_at!);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Kayıt ekle',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 16),
            section(
              'Emzirme',
              Row(children: [
                for (final side in BreastSide.values) ...[
                  pill(
                    '${side.label} göğüs',
                    feeding != null
                        ? null
                        : () => widget.onAction(
                            (p, id) => p.startBreastFeeding(id, side)),
                    icon: Icons.play_arrow_rounded,
                  ),
                  if (side == BreastSide.sol) const SizedBox(width: 10),
                ],
              ]),
              note: feeding != null
                  ? 'sürüyor'
                  : prevSide == null
                      ? 'zamanlayıcı başlar'
                      : 'önceki: ${prevSide.label}',
            ),
            section(
              'Biberon',
              Row(
                children: [
                  IconButton.outlined(
                    tooltip: '10 ml azalt',
                    onPressed:
                        _ml <= 10 ? null : () => setState(() => _ml -= 10),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  SizedBox(
                    width: 84,
                    child: Text('$_ml ml',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w900)),
                  ),
                  IconButton.outlined(
                    tooltip: '10 ml artır',
                    onPressed:
                        _ml >= 300 ? null : () => setState(() => _ml += 10),
                    icon: const Icon(Icons.add_rounded),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.button,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(96, 48),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () {
                      final at = _at ?? DateTime.now();
                      widget.onAction(
                          (p, id) => p.logBottle(id, _ml.toDouble(), at));
                    },
                    child: const Text('Kaydet'),
                  ),
                ],
              ),
              note: atLabel,
            ),
            section(
              'Bez',
              Row(children: [
                for (final t in DiaperType.values) ...[
                  pill(
                    t == DiaperType.both ? 'İkisi' : t.label,
                    () {
                      final at = _at ?? DateTime.now();
                      widget.onAction((p, id) => p.logDiaper(id, t, at));
                    },
                  ),
                  if (t != DiaperType.both) const SizedBox(width: 8),
                ],
              ]),
              note: atLabel,
            ),
            section(
              'Uyku',
              Row(children: [
                pill(
                  sleep != null ? 'Uyku sürüyor' : 'Uyku başlat',
                  sleep != null
                      ? null
                      : () => widget.onAction((p, id) => p.startSleep(id)),
                  icon: Icons.bedtime_outlined,
                ),
              ]),
            ),
            TextButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule_outlined),
              label: Text(_at == null
                  ? 'Biberon ve bez için saati değiştir'
                  : 'Saat: ${hm(_at!)} (değiştir)'),
            ),
          ],
        ),
      ),
    );
  }
}
