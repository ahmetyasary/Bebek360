import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Tarih + saat seçen düğme ("16 Ara 2026 · 14:30"). Gelecek seçilemez.
class DateTimeButton extends StatelessWidget {
  final DateTime value;
  final DateTime firstDate;
  final ValueChanged<DateTime> onChanged;
  final bool withTime;

  const DateTimeButton({
    super.key,
    required this.value,
    required this.firstDate,
    required this.onChanged,
    this.withTime = true,
  });

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: value.isAfter(now) ? now : value,
      firstDate: firstDate,
      lastDate: now,
    );
    if (d == null || !context.mounted) return;
    if (!withTime) {
      onChanged(DateTime(d.year, d.month, d.day, value.hour, value.minute));
      return;
    }
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(value),
    );
    if (t == null) return;
    var picked = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (picked.isAfter(now)) picked = now;
    onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final time = TimeOfDay.fromDateTime(value);
    final label = withTime
        ? '${loc.formatMediumDate(value)} · ${loc.formatTimeOfDay(time, alwaysUse24HourFormat: true)}'
        : loc.formatMediumDate(value);
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
      onPressed: () => _pick(context),
      icon: Icon(withTime ? Icons.schedule_outlined : Icons.event_outlined),
      label: Text(label),
    );
  }
}

/// Alt sayfa başlığı (22/w900) — mevcut sayfalarla aynı.
class SheetTitle extends StatelessWidget {
  final String text;
  const SheetTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900));
}

/// Küçük bölüm etiketi (sayfa içinde "Kaka", "Cilt" gibi).
class FieldLabel extends StatelessWidget {
  final String text;
  final String? hint;
  const FieldLabel(this.text, {super.key, this.hint});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(text,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          if (hint != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(hint!,
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: muted)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ekran altındaki kaynak/uyarı notu (12/w600, soluk).
class FootNote extends StatelessWidget {
  final String text;
  const FootNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
        child: Text(text,
            style: TextStyle(
                fontSize: 12,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

/// "Silinsin mi?" onayı.
Future<bool> confirmDelete(
    BuildContext context, String title, String body) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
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
  return ok == true;
}

/// Seçilebilir çip: seçili değilken çerçeveli, seçiliyken dolu (beyaz yazı,
/// `palette.button` — 4.5:1). Tema çipi her durumda dolu olduğu için ayrı.
class SelectChip extends StatelessWidget {
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  const SelectChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    return FilterChip(
      showCheckmark: false,
      label: Text(label),
      selected: selected,
      backgroundColor: Colors.transparent,
      selectedColor: palette.button,
      side:
          BorderSide(color: selected ? palette.button : scheme.outlineVariant),
      labelStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : scheme.onSurface),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: (s) {
        HapticFeedback.selectionClick();
        onSelected(s);
      },
    );
  }
}

/// Alt sayfa form iskeleti: alanlar kayar, düğme altta sabit ve klavye
/// açılınca onunla birlikte yukarı kalkar.
class FormSheet extends StatelessWidget {
  final List<Widget> children;
  final Widget button;
  const FormSheet({super.key, required this.children, required this.button});

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: button,
              ),
            ],
          ),
        ),
      );
}
