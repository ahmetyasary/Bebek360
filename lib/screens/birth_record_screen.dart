import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/birth_prep.dart';
import '../providers/baby_provider.dart';
import '../providers/theme_provider.dart';
import '../theme/app_theme.dart';

/// "Bebek doğdu": doğum tarihi/saati, isim, cinsiyet ve ilk ölçümler.
/// Kaydedince bebek doğum sonrası moda geçer.
class BirthRecordScreen extends StatefulWidget {
  final Baby baby;
  const BirthRecordScreen({super.key, required this.baby});

  @override
  State<BirthRecordScreen> createState() => _BirthRecordScreenState();
}

class _BirthRecordScreenState extends State<BirthRecordScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _place = TextEditingController();
  final _weight = TextEditingController();
  final _length = TextEditingController();
  final _head = TextEditingController();

  late DateTime _date;
  late TimeOfDay _time;
  late BabyGender _gender;
  DeliveryType? _delivery;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    _time = TimeOfDay.fromDateTime(now);
    _name = TextEditingController(text: widget.baby.name);
    _gender = widget.baby.gender;
  }

  @override
  void dispose() {
    for (final c in [_name, _place, _weight, _length, _head]) {
      c.dispose();
    }
    super.dispose();
  }

  DateTime get _birthDateTime =>
      DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      // Erken doğum olabilir; TDT'den 20 hafta öncesine kadar.
      firstDate: now.subtract(const Duration(days: 140)),
      lastDate: now,
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

  String? _validateOptional(
      String? v, double? Function(String) parse, String message) {
    if (v == null || v.trim().isEmpty) return null;
    return parse(v) == null ? message : null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_birthDateTime.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Doğum zamanı gelecekte olamaz')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bebek doğdu olarak kaydedilsin mi?'),
        content: const Text(
            'Uygulama doğum sonrası takibe geçer. Yanlışlık olursa bebeği '
            'düzenle ekranından "Bekleniyor"a geri alabilirsin.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kaydet')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final info = BirthInfo(
      deliveryType: _delivery,
      place: _place.text,
      weightKg: parseWeightKg(_weight.text),
      lengthCm: parseCm(_length.text),
      headCm: parseCm(_head.text, min: 20, max: 45),
    );
    final messenger = ScaffoldMessenger.of(context);
    HapticFeedback.heavyImpact();
    if (_gender != widget.baby.gender) {
      context.read<ThemeProvider>().setBabyTheme(_gender.theme);
    }
    // Yerel durum hemen güncellenir (Bugün sekmesi doğum sonrasına geçer);
    // sunucu yazması arka planda.
    context
        .read<BabyProvider>()
        .recordBirth(
          widget.baby,
          birthDate: _birthDateTime,
          info: info,
          name: _name.text.trim(),
          gender: _gender,
        )
        .catchError((Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Kaydedilemedi. Bağlantını kontrol et.'))));
    final name = _name.text.trim();
    messenger.showSnackBar(SnackBar(
        content:
            Text(name.isEmpty ? 'Hoş geldin bebek!' : 'Hoş geldin $name!')));
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final palette = context.baby;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Bebek doğdu')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Text(
              'Ölçümler isteğe bağlı; sonra Gelişim ekranından da '
              'ekleyebilirsin.',
              style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52)),
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(loc.formatMediumDate(_date)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52)),
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule_outlined),
                    label: Text(_time.format(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Bebeğin adı'),
            ),
            const SizedBox(height: 16),
            const Text('Cinsiyet',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            SegmentedButton<BabyGender>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: BabyGender.girl, label: Text('Kız')),
                ButtonSegment(value: BabyGender.boy, label: Text('Erkek')),
                ButtonSegment(
                    value: BabyGender.unknown, label: Text('Belirtme')),
              ],
              selected: {_gender},
              onSelectionChanged: (s) => setState(() => _gender = s.first),
            ),
            const SizedBox(height: 16),
            const Text('Doğum şekli',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            SegmentedButton<DeliveryType>(
              showSelectedIcon: false,
              emptySelectionAllowed: true,
              segments: [
                for (final t in DeliveryType.values)
                  ButtonSegment(value: t, label: Text(t.label)),
              ],
              selected: {if (_delivery != null) _delivery!},
              onSelectionChanged: (s) =>
                  setState(() => _delivery = s.isEmpty ? null : s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _place,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Doğum yeri'),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _weight,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Kilo', hintText: '3,250', suffixText: 'kg'),
                    validator: (v) =>
                        _validateOptional(v, parseWeightKg, 'Geçersiz'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _length,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Boy', suffixText: 'cm'),
                    validator: (v) =>
                        _validateOptional(v, (s) => parseCm(s), 'Geçersiz'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _head,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Baş çevresi', suffixText: 'cm'),
                    validator: (v) => _validateOptional(
                        v, (s) => parseCm(s, min: 20, max: 45), 'Geçersiz'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: palette.button,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 52),
                shape: const StadiumBorder(),
              ),
              onPressed: _save,
              icon: const Icon(Icons.child_care_outlined),
              label: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}
