import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/health_log.dart';
import '../providers/baby_provider.dart';
import '../theme/baby_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/date_time_button.dart';
import 'baby_today_screen.dart' show RoleChip, hm;

IconData healthIcon(HealthKind k) => switch (k) {
      HealthKind.fever => Icons.thermostat_outlined,
      HealthKind.medicine => Icons.medication_outlined,
      HealthKind.doctor => Icons.medical_services_outlined,
    };

/// Sağlık günlüğü: ateş, ilaç, doktor ziyareti. Canlı, Anne/Baba etiketli.
class HealthLogScreen extends StatefulWidget {
  const HealthLogScreen({super.key});

  @override
  State<HealthLogScreen> createState() => _HealthLogScreenState();
}

class _HealthLogScreenState extends State<HealthLogScreen> {
  String? _babyId;
  Stream<List<HealthEntry>>? _log;
  HealthKind? _filter; // null = tümü

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<BabyProvider>().selectedBaby?.id;
    if (id == _babyId) return;
    _babyId = id;
    _log = id == null ? null : context.read<BabyProvider>().healthLog(id);
  }

  Future<void> _delete(Baby baby, HealthEntry e) async {
    final loc = MaterialLocalizations.of(context);
    final ok = await confirmDelete(context, 'Kayıt silinsin mi?',
        '${e.title}, ${loc.formatShortMonthDay(e.time)} ${hm(e.time)}');
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    context.read<BabyProvider>().deleteHealth(baby.id, e.id).catchError(
        (Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Silinemedi. Bağlantını kontrol et.'))));
  }

  @override
  Widget build(BuildContext context) {
    final baby = context.watch<BabyProvider>().selectedBaby;
    final scheme = Theme.of(context).colorScheme;
    if (baby == null || _log == null) {
      return const Center(child: Text('Önce bebek ekleyin'));
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: context.baby.button,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          useSafeArea: true,
          builder: (_) => _AddHealthSheet(baby: baby, kind: _filter),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kayıt ekle',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      ),
      body: StreamBuilder<List<HealthEntry>>(
        stream: _log,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Kayıtlar yüklenemedi'));
          }
          final all = snap.data;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final shown = _filter == null
              ? all
              : all.where((e) => e.kind == _filter).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              SegmentedButton<HealthKind?>(
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment(value: null, label: Text('Tümü')),
                  for (final k in HealthKind.values)
                    ButtonSegment(value: k, label: Text(k.label)),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
              const SizedBox(height: 14),
              AnimatedSwitcher(
                duration: AppMotion.medium,
                switchInCurve: AppMotion.curve,
                child: shown.isEmpty
                    ? Container(
                        key: ValueKey('empty-$_filter'),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Text(
                          switch (_filter) {
                            null =>
                              'Henüz kayıt yok. Ateş ölçümü, verilen ilaç ya '
                                  'da doktor ziyaretini buraya girebilirsin; '
                                  'eşin de anında görür.',
                            HealthKind.fever => 'Ateş ölçümü girilmedi.',
                            HealthKind.medicine => 'İlaç kaydı yok.',
                            HealthKind.doctor => 'Doktor ziyareti girilmedi.',
                          },
                          style: TextStyle(
                              height: 1.45, color: scheme.onSurfaceVariant),
                        ),
                      )
                    : Container(
                        key: ValueKey('list-$_filter'),
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < shown.length; i++)
                              _HealthRow(
                                key: ValueKey(shown[i].id),
                                entry: shown[i],
                                showDivider: i < shown.length - 1,
                                onDelete: () => _delete(baby, shown[i]),
                              ),
                          ],
                        ),
                      ),
              ),
              const FootNote(
                  'Uygulama ateşi ya da ilacı değerlendirmez, doz önermez; '
                  'yalnızca girdiğini kaydeder. Endişelendiğinde doktoruna '
                  'danış.'),
            ],
          );
        },
      ),
    );
  }
}

class _HealthRow extends StatelessWidget {
  final HealthEntry entry;
  final bool showDivider;
  final VoidCallback onDelete;
  const _HealthRow({
    super.key,
    required this.entry,
    required this.showDivider,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final loc = MaterialLocalizations.of(context);
    final palette = context.baby;
    final when = '${loc.formatShortMonthDay(entry.time)} · ${hm(entry.time)}';
    return Column(
      children: [
        Dismissible(
          key: ValueKey('h-${entry.id}'),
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
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: palette.tint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(healthIcon(entry.kind),
                        size: 20, color: palette.deep),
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
                            [when, if (entry.detail.isNotEmpty) entry.detail]
                                .join(' · '),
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
        ),
        if (showDivider) Divider(height: 1, color: scheme.outlineVariant),
      ],
    );
  }
}

class _AddHealthSheet extends StatefulWidget {
  final Baby baby;
  final HealthKind? kind;
  const _AddHealthSheet({required this.baby, this.kind});

  @override
  State<_AddHealthSheet> createState() => _AddHealthSheetState();
}

class _AddHealthSheetState extends State<_AddHealthSheet> {
  final _form = GlobalKey<FormState>();
  late HealthKind _kind = widget.kind ?? HealthKind.fever;
  DateTime _time = DateTime.now();
  TempSite _site = TempSite.armpit;
  final _temp = TextEditingController();
  final _medicine = TextEditingController();
  final _dose = TextEditingController();
  final _doctor = TextEditingController();
  final _reason = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    for (final c in [_temp, _medicine, _dose, _doctor, _reason, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (_kind == HealthKind.doctor &&
        _doctor.text.trim().isEmpty &&
        _reason.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Doktor ya da neden alanlarından birini doldurun')));
      return;
    }
    HapticFeedback.lightImpact();
    final entry = HealthEntry(
      id: '',
      kind: _kind,
      time: _time,
      temp: _kind == HealthKind.fever ? parseTemp(_temp.text) : null,
      site: _kind == HealthKind.fever ? _site : null,
      medicine: _kind == HealthKind.medicine ? _medicine.text : null,
      dose: _kind == HealthKind.medicine ? _dose.text : null,
      doctor: _kind == HealthKind.doctor ? _doctor.text : null,
      reason: _kind == HealthKind.doctor ? _reason.text : null,
      note: _note.text,
    );
    final messenger = ScaffoldMessenger.of(context);
    context.read<BabyProvider>().logHealth(widget.baby.id, entry).catchError(
        (Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Kaydedilemedi. Bağlantını kontrol et.'))));
    Navigator.of(context).pop();
  }

  String? _required(String? v) =>
      v == null || v.trim().isEmpty ? 'Gerekli' : null;

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final fields = switch (_kind) {
      HealthKind.fever => [
          TextFormField(
            controller: _temp,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Ölçülen ateş', suffixText: '°C'),
            validator: (v) => v == null || parseTemp(v) == null
                ? '34–43 arasında bir değer girin'
                : null,
          ),
          const FieldLabel('Ölçüm yeri'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in TempSite.values)
                SelectChip(
                  label: s.label,
                  selected: _site == s,
                  onSelected: (_) => setState(() => _site = s),
                ),
            ],
          ),
        ],
      HealthKind.medicine => [
          TextFormField(
            controller: _medicine,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'İlaç adı'),
            validator: _required,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _dose,
            decoration: const InputDecoration(
                labelText: 'Verilen miktar',
                hintText: 'Ör. 2,5 ml ya da 1 damla'),
          ),
        ],
      HealthKind.doctor => [
          TextFormField(
            controller: _doctor,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Doktor / kurum',
                hintText: 'Görüşülen kişi ya da yer'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _reason,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Neden', hintText: 'Ör. 2. ay kontrolü'),
          ),
        ],
    };

    return Form(
      key: _form,
      child: FormSheet(
        button: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: palette.button,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 52),
            shape: const StadiumBorder(),
          ),
          onPressed: _save,
          child: const Text('Kaydet'),
        ),
        children: [
          const SheetTitle('Sağlık kaydı'),
          const SizedBox(height: 12),
          SegmentedButton<HealthKind>(
            showSelectedIcon: false,
            segments: [
              for (final k in HealthKind.values)
                ButtonSegment(
                    value: k, icon: Icon(healthIcon(k)), label: Text(k.label)),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 12),
          DateTimeButton(
            value: _time,
            firstDate: widget.baby.birthDate ?? DateTime(2000),
            onChanged: (t) => setState(() => _time = t),
          ),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: AppMotion.medium,
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: Column(
              key: ValueKey(_kind),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: fields,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)'),
          ),
        ],
      ),
    );
  }
}
