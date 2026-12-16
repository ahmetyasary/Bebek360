import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/pregnancy.dart';
import '../providers/baby_provider.dart';
import '../providers/theme_provider.dart';
import '../theme/baby_palette.dart';

/// Bebek ekleme / düzenleme.
///
/// - Bekleniyor: isim isteğe bağlı; SAT girilirse TDT otomatik hesaplanır
///   (SAT + 280 gün), ultrason TDT'si elle değiştirilebilir.
/// - Doğdu: isim ve doğum tarihi zorunlu.
/// Cinsiyet seçimi uygulama temasını (nötr/kız/erkek) değiştirir.
class AddBabyScreen extends StatefulWidget {
  /// Doluysa düzenleme modu.
  final Baby? baby;

  const AddBabyScreen({super.key, this.baby});

  @override
  State<AddBabyScreen> createState() => _AddBabyScreenState();
}

class _AddBabyScreenState extends State<AddBabyScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late BabyStatus _status;
  late BabyGender _gender;
  DateTime? _lastPeriodDate;
  DateTime? _dueDate;
  DateTime? _birthDate;
  File? _selectedImage;
  bool _isLoading = false;

  bool get _isEdit => widget.baby != null;
  bool get _isExpected => _status == BabyStatus.expected;

  @override
  void initState() {
    super.initState();
    final b = widget.baby;
    _nameController = TextEditingController(text: b?.name ?? '');
    _status = b?.status ?? BabyStatus.expected;
    _gender = b?.gender ?? BabyGender.unknown;
    _lastPeriodDate = b?.lastPeriodDate;
    _dueDate = b?.dueDate;
    _birthDate = b?.birthDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String _fmt(DateTime? d) => d == null
      ? 'Seçilmedi'
      : // Yıl görünsün: TDT çoğu zaman gelecek yıla düşer.
      MaterialLocalizations.of(context).formatFullDate(d);

  Future<DateTime?> _pick(DateTime? initial, DateTime first, DateTime last) {
    final init = initial == null
        ? (DateTime.now().isAfter(last) ? last : DateTime.now())
        : (initial.isBefore(first)
            ? first
            : initial.isAfter(last)
                ? last
                : initial);
    return showDatePicker(
      context: context,
      initialDate: init,
      firstDate: first,
      lastDate: last,
    );
  }

  Future<void> _pickLastPeriod() async {
    final now = DateTime.now();
    // Gebelik en fazla ~44 hafta sürer; daha eski SAT anlamsız.
    final picked = await _pick(
        _lastPeriodDate, now.subtract(const Duration(days: 44 * 7)), now);
    if (picked == null) return;
    setState(() {
      _lastPeriodDate = picked;
      _dueDate = dueDateFromLastPeriod(picked);
    });
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await _pick(
      _dueDate,
      now.subtract(const Duration(days: 4 * 7)),
      now.add(const Duration(days: kPregnancyDays)),
    );
    if (picked == null) return;
    setState(() {
      _dueDate = picked;
      // TDT elle değiştiyse SAT ile çelişmesin.
      if (_lastPeriodDate != null &&
          daysBetween(dueDateFromLastPeriod(_lastPeriodDate!), picked) != 0) {
        _lastPeriodDate = null;
      }
    });
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await _pick(
        _birthDate, now.subtract(const Duration(days: 365 * 5)), now);
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _pickImage() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (image != null) setState(() => _selectedImage = File(image.path));
  }

  Future<void> _confirmDelete() async {
    final baby = widget.baby!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${baby.displayName} silinsin mi?'),
        content: const Text(
            'Bebeğin tüm kayıtları (beslenme, bez, uyku, gelişim, aşı, ek gıda, '
            'ateş/ilaç, tekme, kasılma, anne kilosu, çanta, doğum planı) '
            'ailenin iki üyesi için de kalıcı '
            'olarak silinir. Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kalıcı olarak sil'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final provider = context.read<BabyProvider>();
    // Silme sürerken ekran kilitlenir (birkaç saniye sürebilir).
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Expanded(child: Text('Siliniyor…')),
          ]),
        ),
      ),
    );
    try {
      await provider.deleteBaby(baby.id);
      nav.popUntil((r) => r.isFirst);
      messenger.showSnackBar(const SnackBar(content: Text('Bebek silindi')));
    } catch (_) {
      nav.pop(); // ilerleme penceresi
      messenger.showSnackBar(
          const SnackBar(content: Text('Silinemedi. Bağlantını kontrol et.')));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isExpected && _dueDate == null) {
      _snack('Son adet tarihini ya da tahmini doğum tarihini girin');
      return;
    }
    if (!_isExpected && _birthDate == null) {
      _snack('Doğum tarihini girin');
      return;
    }

    setState(() => _isLoading = true);
    final babyProvider = context.read<BabyProvider>();
    final themeProvider = context.read<ThemeProvider>();

    final old = widget.baby;
    // copyWith null'a çekemediği için yeni nesne kuruyoruz; kayıt listeleri
    // (beslenme, uyku vb.) bellekte kaybolmasın diye eskisinden taşınır.
    final draft = Baby(
      id: old?.id ?? '',
      name: _nameController.text.trim(),
      gender: _gender,
      status: _status,
      lastPeriodDate: _lastPeriodDate,
      dueDate: _dueDate,
      birthDate: _isExpected ? null : _birthDate,
      photoUrl: old?.photoUrl,
      feedings: old?.feedings ?? const [],
      diapers: old?.diapers ?? const [],
      sleeps: old?.sleeps ?? const [],
      growthMeasurements: old?.growthMeasurements ?? const [],
      moments: old?.moments ?? const [],
      vaccines: old?.vaccines ?? const [],
      allergies: old?.allergies ?? const [],
    );

    try {
      if (_isEdit) {
        await babyProvider.updateBaby(draft);
      } else {
        await babyProvider.addBaby(draft, _selectedImage);
      }
      themeProvider.setBabyTheme(_gender.theme);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      _snack(_isEdit ? 'Bilgiler güncellendi' : 'Bebek eklendi');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) _snack('Hata: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    // Cinsiyet seçildikçe ekranın vurgu rengi anında değişsin (önizleme).
    final palette = BabyPalette.of(_gender.theme);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Bebeği düzenle' : 'Bebek ekle'),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: 'Bebeği sil',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              if (!_isEdit) ...[
                Center(
                  child: GestureDetector(
                    onTap: _pickImage,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: palette.tint,
                        shape: BoxShape.circle,
                        image: _selectedImage != null
                            ? DecorationImage(
                                image: FileImage(_selectedImage!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _selectedImage == null
                          ? Icon(Icons.add_a_photo_outlined,
                              size: 36, color: palette.deep)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              const _SectionLabel('Durum'),
              SegmentedButton<BabyStatus>(
                segments: const [
                  ButtonSegment(
                    value: BabyStatus.expected,
                    label: Text('Bekleniyor'),
                    icon: Icon(Icons.pregnant_woman_outlined),
                  ),
                  ButtonSegment(
                    value: BabyStatus.born,
                    label: Text('Doğdu'),
                    icon: Icon(Icons.child_care_outlined),
                  ),
                ],
                selected: {_status},
                onSelectionChanged: (s) => setState(() => _status = s.first),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: _isExpected
                      ? 'Bebeğin adı (isteğe bağlı)'
                      : 'Bebeğin adı',
                  prefixIcon: const Icon(Icons.badge_outlined),
                ),
                validator: (v) =>
                    !_isExpected && (v == null || v.trim().isEmpty)
                        ? 'Lütfen bebeğin adını girin'
                        : null,
              ),
              const SizedBox(height: 20),
              const _SectionLabel('Cinsiyet'),
              SegmentedButton<BabyGender>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                      value: BabyGender.unknown, label: Text('Sürpriz')),
                  ButtonSegment(value: BabyGender.girl, label: Text('Kız')),
                  ButtonSegment(value: BabyGender.boy, label: Text('Erkek')),
                ],
                selected: {_gender},
                onSelectionChanged: (s) => setState(() => _gender = s.first),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  'Uygulamanın renkleri bu seçime göre değişir.',
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOutCubic,
                child: _isExpected
                    ? _PregnancyDates(
                        key: const ValueKey('expected'),
                        lastPeriodText: _fmt(_lastPeriodDate),
                        dueText: _fmt(_dueDate),
                        dueDate: _dueDate,
                        onPickLastPeriod: _pickLastPeriod,
                        onPickDue: _pickDueDate,
                        accent: palette.deep,
                        tint: palette.tint,
                      )
                    : _DateField(
                        key: const ValueKey('born'),
                        label: 'Doğum tarihi',
                        value: _fmt(_birthDate),
                        icon: Icons.cake_outlined,
                        onTap: _pickBirthDate,
                      ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.button,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _isLoading ? null : _save,
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isEdit ? 'Kaydet' : 'Ekle'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      );
}

class _DateField extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  const _DateField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon),
          ),
          child: Text(value),
        ),
      );
}

/// SAT + TDT alanları ve hesaplanan gebelik haftası önizlemesi.
class _PregnancyDates extends StatelessWidget {
  final String lastPeriodText;
  final String dueText;
  final DateTime? dueDate;
  final VoidCallback onPickLastPeriod;
  final VoidCallback onPickDue;
  final Color accent;
  final Color tint;

  const _PregnancyDates({
    super.key,
    required this.lastPeriodText,
    required this.dueText,
    required this.dueDate,
    required this.onPickLastPeriod,
    required this.onPickDue,
    required this.accent,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ga = dueDate == null ? null : GestationalAge.fromDueDate(dueDate!);
    final left = dueDate == null ? null : daysBetween(DateTime.now(), dueDate!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DateField(
          label: 'Son adet tarihi (ilk gün)',
          value: lastPeriodText,
          icon: Icons.event_outlined,
          onTap: onPickLastPeriod,
        ),
        const SizedBox(height: 12),
        _DateField(
          label: 'Tahmini doğum tarihi',
          value: dueText,
          icon: Icons.event_available_outlined,
          onTap: onPickDue,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text(
            'Doktorunuz ultrasona göre farklı bir tarih verdiyse onu girin.',
            style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (ga != null) ...[
          const SizedBox(height: 16),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_month_outlined, color: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    ga.totalDays < 0
                        ? 'Tarihleri kontrol edin'
                        : '${ga.weeks}. hafta ${ga.days}. gün · ${ga.trimester}. trimester'
                            '${left != null && left >= 0 ? '\nDoğuma $left gün' : ''}',
                    style: text.bodyMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
