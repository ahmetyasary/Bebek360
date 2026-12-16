import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/vaccine_schedule.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/date_time_button.dart';
import '../theme/baby_palette.dart';
import 'baby_today_screen.dart' show RoleChip;

/// Ulusal aşı takvimi: doğum tarihine göre önerilen tarihler, yapılan dozlar
/// (eşler ortak işaretler), gecikenler ve sıradaki doz.
class VaccineScheduleScreen extends StatefulWidget {
  const VaccineScheduleScreen({super.key});

  @override
  State<VaccineScheduleScreen> createState() => _VaccineScheduleScreenState();
}

class _VaccineScheduleScreenState extends State<VaccineScheduleScreen> {
  Stream<Map<String, DoseRecord>>? _records;
  String? _babyId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<BabyProvider>().selectedBaby?.id;
    if (id != _babyId) {
      _babyId = id;
      _records =
          id == null ? null : context.read<BabyProvider>().doseRecords(id);
    }
  }

  void _openDose(Baby baby, ScheduledDose dose, DoseRecord? record) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _DoseSheet(baby: baby, dose: dose, record: record),
    );
  }

  @override
  Widget build(BuildContext context) {
    final baby = context.watch<BabyProvider>().selectedBaby;
    final birth = baby?.birthDate;
    final stream = _records;

    if (baby == null || stream == null) {
      return const Center(child: Text('Önce bebek ekleyin'));
    }
    if (baby.status == BabyStatus.expected || birth == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _Note(
            icon: Icons.info_outline_rounded,
            text: 'Aşı tarihleri doğum tarihinden hesaplanır. Bebek doğunca '
                '"Bebek doğdu" ile kaydettiğinizde takvim burada tarihleriyle '
                'görünür. İlk doz (Hepatit B) doğumda yapılır.',
          ),
          const SizedBox(height: 14),
          for (final (_, doses) in groupedSchedule())
            _GroupCard(
              title: doses.first.ageLabel,
              children: [
                for (final d in doses)
                  _DoseRow(dose: d, status: null, record: null, birth: null),
              ],
            ),
          const _SourceNote(),
        ],
      );
    }

    return StreamBuilder<Map<String, DoseRecord>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('Aşı kayıtları yüklenemedi'));
        }
        final records = snap.data;
        if (records == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final today = DateTime.now();
        final loc = MaterialLocalizations.of(context);
        final statuses = {
          for (final d in kVaccineSchedule)
            d.id: doseStatus(d, birth, records[d.id], today),
        };
        final done = statuses.values.where((s) => s == DoseStatus.done).length;
        final overdue =
            kVaccineSchedule.where((d) => statuses[d.id] == DoseStatus.overdue);
        final next = kVaccineSchedule
            .where((d) => statuses[d.id] != DoseStatus.done)
            .toList()
          ..sort((a, b) => a.ageMonths.compareTo(b.ageMonths));

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _SummaryCard(
              done: done,
              total: kVaccineSchedule.length,
              next: next.isEmpty ? null : next.first,
              birth: birth,
              today: today,
            ),
            if (overdue.isNotEmpty) ...[
              const SizedBox(height: 12),
              _Note(
                icon: Icons.event_busy_outlined,
                text: 'Önerilen tarihi geçmiş ${overdue.length} doz işaretli '
                    'değil. Yapıldıysa işaretleyin; yapılmadıysa aile '
                    'hekiminizle görüşün.',
              ),
            ],
            const SizedBox(height: 14),
            for (final (_, doses) in groupedSchedule())
              _GroupCard(
                title: doses.first.ageLabel,
                trailing: loc.formatMediumDate(doses.first.dueDate(birth)),
                children: [
                  for (final d in doses)
                    _DoseRow(
                      dose: d,
                      status: statuses[d.id],
                      record: records[d.id],
                      birth: birth,
                      onTap: () => _openDose(baby, d, records[d.id]),
                    ),
                ],
              ),
            const _SourceNote(),
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final int done;
  final int total;
  final ScheduledDose? next;
  final DateTime birth;
  final DateTime today;
  const _SummaryCard({
    required this.done,
    required this.total,
    required this.next,
    required this.birth,
    required this.today,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final loc = MaterialLocalizations.of(context);
    String nextLine() {
      final n = next;
      if (n == null) return 'Takvimdeki tüm dozlar işaretli.';
      final due = n.dueDate(birth);
      final days =
          due.difference(DateTime(today.year, today.month, today.day)).inDays;
      final when = days == 0
          ? 'bugün'
          : days > 0
              ? '$days gün sonra'
              : '${-days} gün geçti';
      return 'Sıradaki: ${n.vaccine.code} ${n.dose} · '
          '${loc.formatMediumDate(due)} ($when)';
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$done / $total doz',
              style:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: total == 0 ? 0 : done / total),
              duration: AppMotion.slow,
              curve: AppMotion.curve,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 10,
                color: palette.accent,
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? scheme.surfaceContainerHighest
                    : AppColors.track,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(nextLine(),
              style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final String title;
  final String? trailing;
  final List<Widget> children;
  const _GroupCard(
      {required this.title, this.trailing, required this.children});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title.toUpperCase(),
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.muted)),
              ),
              if (trailing != null)
                Text(trailing!,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant)),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

class _DoseRow extends StatelessWidget {
  final ScheduledDose dose;
  final DoseStatus? status;
  final DoseRecord? record;
  final DateTime? birth;
  final VoidCallback? onTap;
  const _DoseRow({
    required this.dose,
    required this.status,
    required this.record,
    required this.birth,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final loc = MaterialLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    final (IconData icon, Color color, String label) = switch (status) {
      DoseStatus.done => (
          Icons.check_circle_rounded,
          dark ? AppColors.sageTint : AppColors.sage,
          'Yapıldı · ${loc.formatShortMonthDay(record!.doneDate)}'
              '${record!.reactions.isEmpty ? '' : ' · ${record!.reactionsLine}'}'
        ),
      DoseStatus.overdue => (
          Icons.error_outline_rounded,
          scheme.error,
          'Tarihi geçti'
        ),
      DoseStatus.due => (Icons.schedule_rounded, palette.accent, 'Yaklaşıyor'),
      DoseStatus.upcoming || null => (
          Icons.radio_button_unchecked_rounded,
          scheme.onSurfaceVariant,
          ''
        ),
    };

    return Semantics(
      button: onTap != null,
      label: '${dose.vaccine.code} ${dose.dose}. ${dose.vaccine.name}. $label',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                AnimatedSwitcher(
                  duration: AppMotion.medium,
                  child: Icon(icon, key: ValueKey(status), color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${dose.vaccine.code} · ${dose.dose}',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      Text(dose.vaccine.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant)),
                      if (label.isNotEmpty)
                        Text(label,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: color)),
                    ],
                  ),
                ),
                if (record?.by != null) RoleChip(role: record!.by!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DoseSheet extends StatefulWidget {
  final Baby baby;
  final ScheduledDose dose;
  final DoseRecord? record;
  const _DoseSheet(
      {required this.baby, required this.dose, required this.record});

  @override
  State<_DoseSheet> createState() => _DoseSheetState();
}

class _DoseSheetState extends State<_DoseSheet> {
  late DateTime _date;
  late Set<VaccineReaction> _reactions;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final due = widget.dose.dueDate(widget.baby.birthDate!);
    // Önerilen tarih geçtiyse onu, yoksa bugünü öner.
    _date = widget.record?.doneDate ?? (due.isBefore(now) ? due : now);
    _note.text = widget.record?.note ?? '';
    _reactions = {...?widget.record?.reactions};
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _run(Future<void> Function(BabyProvider p) action, String ok) {
    HapticFeedback.lightImpact();
    final messenger = ScaffoldMessenger.of(context);
    action(context.read<BabyProvider>()).catchError((Object _) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Kaydedilemedi. Bağlantını kontrol et.')));
    });
    messenger.showSnackBar(SnackBar(content: Text(ok)));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dose;
    final loc = MaterialLocalizations.of(context);
    final palette = context.baby;
    final scheme = Theme.of(context).colorScheme;
    final birth = widget.baby.birthDate!;
    final done = widget.record != null;

    return FormSheet(
      children: [
        Text('${d.vaccine.code} · ${d.dose}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(d.vaccine.name,
            style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(
            'Takvimde: ${d.ageLabel} · ${loc.formatMediumDate(d.dueDate(birth))}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: birth,
              lastDate: DateTime.now(),
            );
            if (picked != null) setState(() => _date = picked);
          },
          icon: const Icon(Icons.event_outlined),
          label: Text('Yapıldığı gün: ${loc.formatMediumDate(_date)}'),
        ),
        const SizedBox(height: 16),
        const FieldLabel('Aşı sonrası', hint: 'gördüysen işaretle'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in VaccineReaction.values)
            SelectChip(
              label: r.label,
              selected: _reactions.contains(r),
              onSelected: (on) =>
                  setState(() => on ? _reactions.add(r) : _reactions.remove(r)),
            ),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: _note,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Not (isteğe bağlı)',
            hintText: 'Ör. aile sağlığı merkezi, ateş kaç derece',
          ),
        ),
        const FootNote('Uygulama aşı sonrası durumu değerlendirmez, yalnızca '
            'kaydeder. Endişelendiğinde doktoruna ya da aile sağlığı '
            'merkezine danış.'),
      ],
      button: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.button,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 52),
              shape: const StadiumBorder(),
            ),
            onPressed: () => _run(
              (p) => p.markDoseDone(
                widget.baby.id,
                DoseRecord(
                    doseId: d.id,
                    doneDate: _date,
                    note: _note.text,
                    reactions: _reactions),
                exists: done,
              ),
              done ? 'Güncellendi' : 'Yapıldı olarak işaretlendi',
            ),
            child: Text(done ? 'Güncelle' : 'Yapıldı olarak işaretle'),
          ),
          if (done)
            TextButton(
              style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48)),
              onPressed: () => _run((p) => p.unmarkDose(widget.baby.id, d.id),
                  'İşaret kaldırıldı'),
              child: const Text('İşareti kaldır'),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Note({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.sageTint,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.sageInk),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: AppColors.sageInk)),
            ),
          ],
        ),
      );
}

class _SourceNote extends StatelessWidget {
  const _SourceNote();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
        child: Text(
          'Kaynak: $kVaccineScheduleSource. Tarihler doğum gününe ay '
          'eklenerek hesaplanır; aşı günü ve ayrıntılar için aile hekiminize '
          'danışın.',
          style: TextStyle(
              fontSize: 12,
              height: 1.45,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}
