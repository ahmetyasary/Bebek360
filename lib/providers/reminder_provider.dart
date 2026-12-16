import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/baby.dart';
import '../models/reminders.dart';
import '../models/vaccine_schedule.dart';
import '../services/notification_service.dart';
import 'baby_provider.dart';

/// Aşı ve gebelik takvimi hatırlatmalarını bu cihazda güncel tutar.
/// Ayar cihaza özeldir (SharedPreferences): her eş kendi telefonunda açar.
class ReminderProvider extends ChangeNotifier {
  static const _key = 'remindersEnabled';

  final SharedPreferences _prefs;
  final NotificationService _service;
  ReminderProvider(this._prefs, {NotificationService? service})
      : _service = service ?? NotificationService.instance;

  bool get enabled => _prefs.getBool(_key) ?? false;

  /// Bu cihazda bekleyen hatırlatma sayısı (son eşitlemeden sonra).
  int? get scheduledCount => _scheduledCount;
  int? _scheduledCount;

  BabyProvider? _babies;
  final _doseSubs = <String, StreamSubscription<Map<String, DoseRecord>>>{};
  final _doses = <String, Map<String, DoseRecord>>{};
  Timer? _debounce;
  String? _lastSignature;

  /// Açar (izin ister). İzin verilmezse false döner, kapalı kalır.
  Future<bool> enable() async {
    final ok = await _service.requestPermission();
    if (!ok) return false;
    await _prefs.setBool(_key, true);
    _lastSignature = null;
    _resubscribe();
    notifyListeners();
    return true;
  }

  Future<void> disable() async {
    await _prefs.setBool(_key, false);
    _debounce?.cancel();
    _cancelSubs();
    _lastSignature = null;
    _scheduledCount = null;
    notifyListeners();
    await _service.cancelAll();
  }

  /// BabyProvider her değiştiğinde çağrılır (ProxyProvider).
  void attach(BabyProvider babies) {
    _babies = babies;
    if (enabled) _resubscribe();
  }

  void _resubscribe() {
    final list = _babies?.babies ?? const <Baby>[];
    final born = {
      for (final b in list)
        if (b.status == BabyStatus.born) b.id,
    };
    // Kalkan bebeklerin aboneliklerini bırak.
    for (final id in _doseSubs.keys.toList()) {
      if (!born.contains(id)) {
        _doseSubs.remove(id)?.cancel();
        _doses.remove(id);
      }
    }
    for (final id in born) {
      _doseSubs.putIfAbsent(
        id,
        () => _babies!.doseRecords(id).listen(
          (m) {
            _doses[id] = m;
            _schedule();
          },
          onError: (Object e) => debugPrint('Aşı kayıtları okunamadı: $e'),
        ),
      );
    }
    _schedule();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), _sync);
  }

  Future<void> _sync() async {
    if (!enabled) return;
    final list = _babies?.babies ?? const <Baby>[];
    // Doğmuş bebeğin aşı kayıtları gelmeden planlama (yanlış hatırlatma olmasın).
    final waiting = list
        .any((b) => b.status == BabyStatus.born && !_doses.containsKey(b.id));
    if (waiting) return;
    final plan = planReminders(
      [for (final b in list) (b, _doses[b.id] ?? const {})],
      DateTime.now(),
    );
    final signature =
        plan.map((r) => '${r.id}@${r.when.millisecondsSinceEpoch}').join(',');
    if (signature == _lastSignature) return;
    _lastSignature = signature;
    await _service.replaceAll(plan);
    _scheduledCount = await _service.pendingCount();
    notifyListeners();
  }

  void _cancelSubs() {
    for (final s in _doseSubs.values) {
      s.cancel();
    }
    _doseSubs.clear();
    _doses.clear();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _cancelSubs();
    super.dispose();
  }
}
