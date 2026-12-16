import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/family.dart';
import '../models/kick_session.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';

/// Tasarımdaki "Tekme sayacı": 10 hareket, halka dolar.
/// 10. harekette oturum aileye kaydedilir (createdByRole ile Anne/Baba).
class KickCounterScreen extends StatefulWidget {
  final Baby baby;
  const KickCounterScreen({super.key, required this.baby});

  @override
  State<KickCounterScreen> createState() => _KickCounterScreenState();
}

class _KickCounterScreenState extends State<KickCounterScreen> {
  final _counter = KickCounter();
  Timer? _ticker;
  bool _saving = false;
  bool _saved = false;
  late final Stream<List<KickSession>> _history;

  @override
  void initState() {
    super.initState();
    _history = context.read<BabyProvider>().kickSessions(widget.baby.id);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Kaydedilmemiş sayım var mı (geri çıkarken sorulur).
  bool get _dirty => _counter.isStarted && !_saved;

  void _startTicker() {
    _ticker ??= Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  void _kick() {
    if (_counter.isComplete) return;
    _counter.kick(DateTime.now());
    _startTicker();
    if (_counter.isComplete) {
      HapticFeedback.heavyImpact();
      _ticker?.cancel();
      _ticker = null;
      _save();
    } else {
      HapticFeedback.lightImpact();
    }
    setState(() {});
  }

  void _undo() {
    if (_saved || !_counter.isStarted) return;
    HapticFeedback.selectionClick();
    setState(_counter.undo);
  }

  void _reset() {
    HapticFeedback.selectionClick();
    _ticker?.cancel();
    _ticker = null;
    setState(() {
      _counter.reset();
      _saved = false;
    });
  }

  Future<void> _save({bool early = false}) async {
    if (_saving || _saved || !_counter.isStarted) return;
    setState(() => _saving = true);
    final session = _counter.toSession(endedAt: early ? DateTime.now() : null);
    try {
      await context
          .read<BabyProvider>()
          .addKickSession(widget.baby.id, session);
      if (!mounted) return;
      setState(() => _saved = true);
      _ticker?.cancel();
      _ticker = null;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Kaydedilemedi. Bağlantını kontrol et.'),
        action: SnackBarAction(label: 'Tekrar dene', onPressed: _save),
      ));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmLeave() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sayım kaydedilmedi'),
        content: Text(
            '${_counter.count} hareket saydın. Çıkarsan bu sayım kaybolacak.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Devam et')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Çık')),
        ],
      ),
    );
    return r ?? false;
  }

  String _status(DateTime now) {
    if (!_counter.isStarted) return 'Hareketi hissedince dokun';
    if (_counter.isComplete) {
      final d = _minutes(_counter.elapsed(now));
      if (_saving) return 'Kaydediliyor…';
      return _saved ? '10 hareket · $d · kaydedildi' : '10 hareket · $d';
    }
    final left = kKickTarget - _counter.count;
    return '$left hareket daha';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final start = _counter.startedAt;
    final elapsed = _counter.elapsed(now);
    final overdue = _counter.isOverdue(now);

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave() && mounted) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Tekme sayacı')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Text(
              'Bebeğin en hareketli olduğu saatte sakin bir yerde otur ya da '
              'yan yat; her hareketi bir kez dokunarak kaydet.',
              style: text.bodyMedium
                  ?.copyWith(height: 1.45, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            Center(
              child: _KickRing(
                count: _counter.count,
                onTap: _kick,
                done: _counter.isComplete,
              ),
            ),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: AppMotion.medium,
              child: Text(
                _status(now),
                key: ValueKey(_status(now)),
                textAlign: TextAlign.center,
                style: text.titleSmall?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _saved ? AppColors.sage : null),
              ),
            ),
            SizedBox(
              height: 48,
              child: Center(
                child: _counter.isComplete
                    ? null
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_counter.isStarted)
                            TextButton.icon(
                              onPressed: _undo,
                              icon: const Icon(Icons.undo_rounded, size: 18),
                              label: const Text('Geri al'),
                            ),
                          if (_counter.isStarted)
                            TextButton.icon(
                              onPressed:
                                  _saving ? null : () => _save(early: true),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: const Text('Bitir ve kaydet'),
                            ),
                        ],
                      ),
              ),
            ),
            if (overdue) ...[
              const _Warning(
                text: '2 saat içinde 10 hareket sayılmadı. Hareketlerde '
                    'azalma hissediyorsan beklemeden doktoruna ya da '
                    'hastaneye başvur.',
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    label: 'Başlangıç',
                    value: start == null
                        ? '—'
                        : TimeOfDay.fromDateTime(start).format(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Stat(
                    label: 'Geçen süre',
                    value: start == null ? '—' : _minutes(elapsed),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Material(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: _counter.isStarted ? _reset : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _saved ? 'Yeni sayım' : 'Sıfırla',
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.muted),
                            ),
                            const SizedBox(height: 2),
                            Icon(Icons.refresh_rounded,
                                size: 26,
                                color: _counter.isStarted
                                    ? palette.deep
                                    : scheme.outline),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _History(stream: _history, babyId: widget.baby.id),
            const SizedBox(height: 16),
            Text(
              'Hareketlerde belirgin azalma fark edersen beklemeden doktoruna '
              'ya da hastaneye başvur. Kaynak: $kKickSource.',
              style: text.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

String _minutes(Duration d) {
  if (d.inMinutes < 1) return '<1 dk';
  if (d.inMinutes < 60) return '${d.inMinutes} dk';
  final m = d.inMinutes % 60;
  return m == 0 ? '${d.inHours} sa' : '${d.inHours} sa $m dk';
}

/// Dolan halka + ortada yaylanan büyük düğme.
class _KickRing extends StatefulWidget {
  final int count;
  final bool done;
  final VoidCallback onTap;
  const _KickRing(
      {required this.count, required this.done, required this.onTap});

  @override
  State<_KickRing> createState() => _KickRingState();
}

class _KickRingState extends State<_KickRing> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final progress = widget.count.clamp(0, kKickTarget) / kKickTarget;

    return SizedBox.square(
      dimension: 248,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: progress),
            duration: AppMotion.slow,
            curve: AppMotion.curve,
            builder: (context, p, _) => CustomPaint(
              size: const Size.square(248),
              painter: _ArcPainter(
                  progress: p, track: AppColors.track, color: palette.accent),
            ),
          ),
          Semantics(
            button: true,
            enabled: !widget.done,
            label: 'Hareket kaydet, ${widget.count} / $kKickTarget',
            excludeSemantics: true,
            child: GestureDetector(
              onTapDown:
                  widget.done ? null : (_) => setState(() => _pressed = true),
              onTapCancel: () => setState(() => _pressed = false),
              onTapUp: widget.done
                  ? null
                  : (_) {
                      setState(() => _pressed = false);
                      widget.onTap();
                    },
              child: AnimatedScale(
                scale: _pressed ? 0.92 : 1,
                duration: AppMotion.fast,
                curve: AppMotion.spring,
                child: AnimatedContainer(
                  duration: AppMotion.medium,
                  curve: AppMotion.curve,
                  width: 188,
                  height: 188,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.done ? AppColors.sage : palette.button,
                    boxShadow: [
                      BoxShadow(
                        color: (widget.done ? AppColors.sage : palette.accent)
                            .withValues(alpha: 0.35),
                        blurRadius: 30,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: AppMotion.fast,
                        transitionBuilder: (child, a) => ScaleTransition(
                          scale: Tween(begin: 0.7, end: 1.0).animate(
                              CurvedAnimation(
                                  parent: a, curve: AppMotion.spring)),
                          child: FadeTransition(opacity: a, child: child),
                        ),
                        child: widget.done
                            ? const Icon(Icons.check_rounded,
                                key: ValueKey('done'),
                                size: 64,
                                color: Colors.white)
                            : Text(
                                '${widget.count}',
                                key: ValueKey(widget.count),
                                style: const TextStyle(
                                  fontSize: 64,
                                  fontWeight: FontWeight.w900,
                                  height: 1,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.done ? 'Tamamlandı' : '/ $kKickTarget hareket',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final double progress;
  final Color track, color;
  _ArcPainter(
      {required this.progress, required this.track, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final c = size.center(Offset.zero);
    final r = size.width / 2 - stroke / 2 - 3;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = track);
    if (progress > 0) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2,
          2 * math.pi * progress, false, p..color = color);
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.progress != progress || old.color != color;
}

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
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
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      );
}

class _Warning extends StatelessWidget {
  final String text;
  const _Warning({required this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: scheme.onErrorContainer)),
          ),
        ],
      ),
    );
  }
}

/// Son sayımlar (aile genelinde, canlı).
class _History extends StatelessWidget {
  final Stream<List<KickSession>> stream;
  final String babyId;
  const _History({required this.stream, required this.babyId});

  Future<bool> _confirmDelete(BuildContext context, KickSession s) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sayım silinsin mi?'),
        content: Text('${s.count} hareketlik bu sayım aileden silinecek. '
            'Geri alınamaz.'),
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
    return r ?? false;
  }

  String _day(BuildContext context, DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Bugün';
    if (diff == 1) return 'Dün';
    return MaterialLocalizations.of(context).formatShortMonthDay(d);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
      ),
      child: StreamBuilder<List<KickSession>>(
        stream: stream,
        builder: (context, snap) {
          final items = snap.data ?? const <KickSession>[];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SON KAYITLAR',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              if (snap.hasError)
                const Text('Kayıtlar yüklenemedi.')
              else if (!snap.hasData)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(),
                )
              else if (items.isEmpty)
                Text('Henüz sayım yok.',
                    style: TextStyle(color: scheme.onSurfaceVariant))
              else
                for (final s in items.take(5))
                  Dismissible(
                    key: ValueKey(s.id),
                    direction: DismissDirection.endToStart,
                    confirmDismiss: (_) => _confirmDelete(context, s),
                    onDismissed: (_) => context
                        .read<BabyProvider>()
                        .deleteKickSession(babyId, s.id),
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(Icons.delete_outline_rounded,
                          color: scheme.error),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Text(
                            '${_day(context, s.startedAt)} · '
                            '${TimeOfDay.fromDateTime(s.startedAt).format(context)}',
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          const Spacer(),
                          Flexible(
                            flex: 3,
                            child: Text(
                              [
                                '${s.count} hareket',
                                _minutes(s.duration),
                                if (s.createdByRole != null)
                                  s.createdByRole!.label,
                              ].join(' · '),
                              textAlign: TextAlign.end,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14, color: scheme.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
