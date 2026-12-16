import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/daily_log.dart';
import '../providers/baby_provider.dart';
import 'baby_today_screen.dart';

/// Kayıtlar sekmesi: beslenme, bez ya da uyku geçmişi (son 100, canlı).
class LogHistoryScreen extends StatefulWidget {
  final LogKind kind;
  const LogHistoryScreen({super.key, required this.kind});

  @override
  State<LogHistoryScreen> createState() => _LogHistoryScreenState();
}

class _LogHistoryScreenState extends State<LogHistoryScreen> {
  Stream<List<LogEntry>>? _stream;
  String? _babyId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<BabyProvider>().selectedBaby?.id;
    if (id != _babyId) {
      _babyId = id;
      _stream = id == null
          ? null
          : context.read<BabyProvider>().logHistory(id, widget.kind);
    }
  }

  Future<void> _delete(LogEntry e) async {
    final id = _babyId;
    if (id == null) return;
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
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    context.read<BabyProvider>().deleteLogEntry(id, e).catchError((Object _) =>
        messenger.showSnackBar(const SnackBar(
            content: Text('Silinemedi. Bağlantını kontrol et.'))));
  }

  @override
  Widget build(BuildContext context) {
    final stream = _stream;
    final scheme = Theme.of(context).colorScheme;
    if (stream == null) {
      return const Center(child: Text('Önce bebek ekleyin'));
    }
    return StreamBuilder<List<LogEntry>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('Kayıtlar yüklenemedi'));
        }
        final entries = snap.data;
        if (entries == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (entries.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'Henüz kayıt yok. Bugün ekranındaki "Kayıt ekle" ile '
                'girebilirsiniz.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
              ),
            ),
          );
        }
        final now = DateTime.now();
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < entries.length; i++)
                    LogEntryTile(
                      key: ValueKey(entries[i].id),
                      entry: entries[i],
                      now: now,
                      showDate: true,
                      showDivider: i < entries.length - 1,
                      onDelete: _delete,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
