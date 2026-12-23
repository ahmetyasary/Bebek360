import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/family.dart';
import '../providers/auth_provider.dart';
import '../providers/family_provider.dart';
import '../theme/app_theme.dart';
import 'delete_account_screen.dart';

enum _Mode { create, join }

/// Girişten sonra, kullanıcının ailesi yoksa gösterilir:
/// - Yeni aile kur (genelde ilk kayıt olan eş)
/// - Eşinin verdiği davet koduyla katıl
class FamilySetupScreen extends StatefulWidget {
  const FamilySetupScreen({super.key});

  @override
  State<FamilySetupScreen> createState() => _FamilySetupScreenState();
}

class _FamilySetupScreenState extends State<FamilySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final _codeController = TextEditingController();
  _Mode _mode = _Mode.create;
  ParentRole _role = ParentRole.anne;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
        text: context.read<FamilyProvider>().suggestedName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final family = context.read<FamilyProvider>();
    try {
      if (_mode == _Mode.create) {
        await family.createFamily(
            role: _role, displayName: _nameController.text);
      } else {
        await family.joinWithCode(_codeController.text,
            role: _role, displayName: _nameController.text);
      }
      HapticFeedback.lightImpact();
      // Yönlendirme yok: RootGate durum değişince ana ekrana geçer.
    } on FamilyException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Bir hata oluştu: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final baby = context.baby.palette;

    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration:
                    BoxDecoration(color: baby.tint, shape: BoxShape.circle),
                child: Icon(Icons.family_restroom_outlined,
                    size: 36, color: baby.deep),
              ),
              const SizedBox(height: 20),
              Text('Ailenizi kuralım',
                  style: text.headlineSmall
                      ?.copyWith(fontSize: 26, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text(
                'Bebek360\'ı eşinizle birlikte kullanırsınız. Biriniz aileyi '
                'kurar, diğeri davet koduyla katılır; tüm kayıtlar ortak olur.',
                style: text.bodyMedium
                    ?.copyWith(height: 1.45, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              SegmentedButton<_Mode>(
                segments: const [
                  ButtonSegment(
                    value: _Mode.create,
                    label: Text('Yeni aile'),
                    icon: Icon(Icons.add_home_outlined),
                  ),
                  ButtonSegment(
                    value: _Mode.join,
                    label: Text('Koda katıl'),
                    icon: Icon(Icons.key_outlined),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: 24),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                child: _mode == _Mode.join
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: TextFormField(
                          controller: _codeController,
                          textCapitalization: TextCapitalization.characters,
                          autocorrect: false,
                          maxLength: 7, // "ABC 123" boşluklu da yazılabilir
                          style: text.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900, letterSpacing: 4),
                          decoration: const InputDecoration(
                            labelText: 'Davet kodu',
                            hintText: 'ABC 123',
                            prefixIcon: Icon(Icons.key_outlined),
                            counterText: '',
                          ),
                          validator: (v) =>
                              InviteCode.isValid(InviteCode.normalize(v ?? ''))
                                  ? null
                                  : 'Eşinin ekranındaki 6 karakterli kodu gir',
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Adın',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Adını gir' : null,
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('Ailedeki rolün',
                    style: text.titleSmall
                        ?.copyWith(fontSize: 15, fontWeight: FontWeight.w800)),
              ),
              SegmentedButton<ParentRole>(
                showSelectedIcon: false,
                segments: [
                  for (final r in ParentRole.values)
                    ButtonSegment(value: r, label: Text(r.label)),
                ],
                selected: {_role},
                onSelectionChanged: (s) => setState(() => _role = s.first),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  'Girdiğin her kayıtta bu etiket görünür.',
                  style: text.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: baby.button,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_mode == _Mode.create
                          ? 'Aileyi kur'
                          : 'Aileye katıl'),
                ),
              ),
              const SizedBox(height: 16),
              // Aile kurmadan da hesaptan çıkılabilmeli ve hesap silinebilmeli.
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => context.read<AuthProvider>().signOut(),
                    child: const Text('Çıkış yap'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const DeleteAccountScreen())),
                    child: const Text('Hesabımı sil'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
