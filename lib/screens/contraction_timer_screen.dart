import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/contraction.dart';
import '../models/family.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';

/// Kasılma zamanlayıcı. Ekran tamamen Firestore akışından beslenir:
/// her dokunuş etkin oturumu günceller; eş aynı oturumu canlı görür,
/// uygulama kapansa da kayıt kaybolmaz.
class ContractionTimerScreen extends StatefulWidget {
  final Baby baby;
  const ContractionTimerScreen({super.key, required this.baby});

  @override
  State<ContractionTimerScreen> createState() => _ContractionTimerScreenState();
}

class _ContractionTimerScreenState extends State<ContractionTimerScreen> {
  late final Stream<List<ContractionSession>> _sessions;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _sessions =
        context.read<BabyProvider>().contractionSessions(widget.baby.id);
    // Saniye sayacı ve "son kasılmadan beri" için. Ekran açıkken hafif.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  BabyProvider get _babies => context.read<BabyProvider>();

  /// Yazmayı beklemeden başlatır. Firestore yerel kopyayı hemen günceller
  /// ve akış anında yenilenir; sunucu onayı beklenirse hızlı dokunuşlar
  /// kaybolur, çevrimdışıyken düğme hiç açılmaz.
  void _run(Future<void> Function() action) {
    action().catchError((Object _) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Kaydedilemedi. Bağlantını kontrol et.')));
    });
  }

  void _toggle(ContractionSession? active) => _run(() async {
        final log = ContractionLog(active?.contractions);
        final now = DateTime.now();
        if (log.isRunning) {
          log.stop(now);
          HapticFeedback.mediumImpact();
        } else {
          log.start(now);
          HapticFeedback.lightImpact();
        }
        if (active == null) {
          await _babies.startContractionSession(widget.baby.id, log);
        } else {
          await _babies.saveContractions(widget.baby.id, active.id, log);
        }
      });

  void _undo(ContractionSession active) => _run(() async {
        HapticFeedback.selectionClick();
        final log = ContractionLog(active.contractions)..undo();
        if (log.isEmpty) {
          await _babies.deleteContractionSession(widget.baby.id, active.id);
        } else {
          await _babies.saveContractions(widget.baby.id, active.id, log);
        }
      });

  void _finish(ContractionSession active) => _run(() async {
        final log = ContractionLog(active.contractions);
        final now = DateTime.now();
        log.stop(now); // süren kasılma varsa kapat
        await _babies.saveContractions(widget.baby.id, active.id, log,
            endedAt: now);
      });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Kasılma zamanlayıcı')),
      body: StreamBuilder<List<ContractionSession>>(
        stream: _sessions,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Kayıtlar yüklenemedi.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final sessions = snap.data!;
          final active = sessions.where((s) => s.isActive).firstOrNull;
          final past = sessions.where((s) => !s.isActive).toList();
          final log = ContractionLog(active?.contractions);
          final now = DateTime.now();
          final summary = log.summary(now);
          final ga = widget.baby.gestationalAge(on: now);
          final preterm = ga != null && ga.weeks < 37 && !log.isEmpty;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text(
                'Kasılma başlayınca dokun, geçince yeniden dokun. Süre ve '
                'aralık kendiliğinden hesaplanır; eşin de canlı görür.',
                style: text.bodyMedium
                    ?.copyWith(height: 1.45, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              Center(
                child: _TimerButton(
                  running: log.current,
                  now: now,
                  enabled: true,
                  onTap: () => _toggle(active),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _sinceLast(log, now),
                textAlign: TextAlign.center,
                style: text.titleSmall
                    ?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              if (active != null)
                SizedBox(
                  height: 48,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () => _undo(active),
                        icon: const Icon(Icons.undo_rounded, size: 18),
                        label: const Text('Son kaydı sil'),
                      ),
                      TextButton.icon(
                        onPressed: () => _finish(active),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Oturumu bitir'),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: _Stat(
                          label: 'Son 1 saat',
                          value: '${summary.count} kasılma')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _Stat(
                          label: 'Ort. süre',
                          value: _fmt(summary.avgDuration))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _Stat(
                          label: 'Ort. aralık',
                          value: _fmt(summary.avgInterval))),
                ],
              ),
              if (summary.meets511) ...[
                const SizedBox(height: 12),
                const _Alert(
                  text: 'Kasılmalar 1 saattir en fazla 5 dakikada bir geliyor '
                      've yaklaşık 1 dakika sürüyor. Hekimini ya da doğum '
                      'yapacağın hastaneyi ara.',
                ),
              ],
              if (preterm) ...[
                const SizedBox(height: 12),
                _Alert(
                  text: '${ga.weeks}. haftadasın. 37. haftadan önce düzenli '
                      'ya da ağrılı kasılmalar erken doğum belirtisi olabilir; '
                      'beklemeden hekimine başvur.',
                ),
              ],
              if (!log.isEmpty) ...[
                const SizedBox(height: 16),
                _SessionList(log: log),
              ],
              if (past.isNotEmpty) ...[
                const SizedBox(height: 16),
                _PastSessions(sessions: past, babyId: widget.baby.id),
              ],
              const SizedBox(height: 16),
              Text(
                'Su gelmesi, kanama ya da bebek hareketlerinde azalma olursa '
                'kasılmaları beklemeden hastaneye başvur. Hekimin farklı bir '
                'eşik söylediyse ona uy. Kaynak: $kContractionSource.',
                style: text.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: scheme.onSurfaceVariant),
              ),
            ],
          );
        },
      ),
    );
  }

  String _sinceLast(ContractionLog log, DateTime now) {
    if (log.isEmpty) return 'Kasılma başlayınca dokun';
    if (log.isRunning) return 'Kasılma sürüyor';
    final since = now.difference(log.items.last.start);
    return 'Son kasılma başlayalı ${_fmt(since)}';
  }
}

/// "45 sn", "6 dk 10 sn", "1 sa 5 dk", null → "—".
String _fmt(Duration? d) {
  if (d == null) return '—';
  final s = d.inSeconds;
  if (s < 60) return '$s sn';
  if (s < 3600) {
    final r = s % 60;
    return r == 0 ? '${s ~/ 60} dk' : '${s ~/ 60} dk $r sn';
  }
  final m = (s % 3600) ~/ 60;
  return m == 0 ? '${s ~/ 3600} sa' : '${s ~/ 3600} sa $m dk';
}

String _clock(Duration d) {
  final m = d.inMinutes.toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

class _TimerButton extends StatefulWidget {
  final Contraction? running;
  final DateTime now;
  final bool enabled;
  final VoidCallback onTap;
  const _TimerButton({
    required this.running,
    required this.now,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_TimerButton> createState() => _TimerButtonState();
}

class _TimerButtonState extends State<_TimerButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final running = widget.running;
    final isRunning = running != null;
    final color = isRunning ? AppColors.sage : palette.button;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: isRunning ? 'Kasılma bitti' : 'Kasılma başladı',
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) {
          setState(() => _pressed = false);
          if (widget.enabled) widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: AppMotion.fast,
          curve: AppMotion.spring,
          child: AnimatedContainer(
            duration: AppMotion.medium,
            curve: AppMotion.curve,
            width: 208,
            height: 208,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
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
                  child: isRunning
                      ? Text(
                          _clock(widget.now.difference(running.start)),
                          key: const ValueKey('clock'),
                          style: const TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.w900,
                            height: 1,
                            color: Colors.white,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        )
                      : const Icon(Icons.play_arrow_rounded,
                          key: ValueKey('play'), size: 56, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  isRunning ? 'Bitti' : 'Başladı',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
                      fontSize: 18, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      );
}

class _Alert extends StatelessWidget {
  final String text;
  const _Alert({required this.text});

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

class _CardBox extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _CardBox({required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: AppColors.muted)),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      );
}

/// Etkin oturumdaki kasılmalar, en yenisi üstte.
class _SessionList extends StatelessWidget {
  final ContractionLog log;
  const _SessionList({required this.log});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final items = log.items;
    return _CardBox(
      title: 'BU OTURUM',
      children: [
        for (var i = items.length - 1; i >= 0 && i >= items.length - 12; i--)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    TimeOfDay.fromDateTime(items[i].start).format(context),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  child: Text(
                    items[i].isRunning
                        ? 'sürüyor'
                        : 'süre ${_fmt(items[i].duration)}',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                Text(
                  log.intervalBefore(i) == null
                      ? ''
                      : 'aralık ${_fmt(log.intervalBefore(i))}',
                  style: TextStyle(fontSize: 14, color: muted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PastSessions extends StatelessWidget {
  final List<ContractionSession> sessions;
  final String babyId;
  const _PastSessions({required this.sessions, required this.babyId});

  String _day(BuildContext context, DateTime d) {
    final now = DateTime.now();
    final diff = DateTime(now.year, now.month, now.day)
        .difference(DateTime(d.year, d.month, d.day))
        .inDays;
    if (diff == 0) return 'Bugün';
    if (diff == 1) return 'Dün';
    return MaterialLocalizations.of(context).formatShortMonthDay(d);
  }

  Future<bool> _confirm(BuildContext context) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Oturum silinsin mi?'),
        content:
            const Text('Bu kasılma kaydı aileden silinecek. Geri alınamaz.'),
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _CardBox(
      title: 'ÖNCEKİ OTURUMLAR',
      children: [
        for (final s in sessions.take(5))
          Dismissible(
            key: ValueKey(s.id),
            direction: DismissDirection.endToStart,
            confirmDismiss: (_) => _confirm(context),
            onDismissed: (_) => context
                .read<BabyProvider>()
                .deleteContractionSession(babyId, s.id),
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 8),
              child: Icon(Icons.delete_outline_rounded, color: scheme.error),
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      [
                        '${s.contractions.length} kasılma',
                        _fmt(
                            (s.endedAt ?? s.startedAt).difference(s.startedAt)),
                        if (s.createdByRole != null) s.createdByRole!.label,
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
  }
}
