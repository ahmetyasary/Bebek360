import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/family_provider.dart';
import '../theme/app_theme.dart';

/// Hesabı kalıcı silme (App Store ve Google Play kuralı: uygulamada hesap
/// açılabiliyorsa uygulamadan silinebilmeli). Ne silineceği ailede başka üye
/// olup olmamasına göre değişir; kullanıcı onaylamadan düğme açılmaz.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  bool _understood = false;
  bool _deleting = false;

  Future<void> _delete() async {
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _deleting = true);
    try {
      await auth.deleteAccount();
      // RootGate giriş ekranına döner; üstte açık ekran kalmasın.
      navigator.popUntil((r) => r.isFirst);
      messenger.showSnackBar(const SnackBar(content: Text('Hesabın silindi')));
    } catch (_) {
      if (mounted) setState(() => _deleting = false);
      messenger.showSnackBar(const SnackBar(
          content: Text('Hesap silinemedi. Bağlantını kontrol edip '
              'tekrar dene.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final family = context.watch<FamilyProvider>().family;
    final hasPartner = (family?.members.length ?? 0) > 1;

    final items = [
      'Giriş bilgilerin ve aile üyeliğin silinir.',
      if (family != null && hasPartner) ...[
        'Bebeğin kayıtları silinmez; eşinin hesabında kalır. Kayıtlarda '
            'yalnızca Anne/Baba etiketi görünür.',
        'Kayıtların da silinmesini istiyorsan önce bebeği düzenleme '
            'ekranından sil.',
      ],
      if (family != null && !hasPartner)
        'Ailede başka üye olmadığı için bebek, tüm kayıtlar ve fotoğraflar '
            'da kalıcı olarak silinir.',
      'Bu işlem geri alınamaz.',
    ];

    return PopScope(
      canPop: !_deleting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Hesabımı sil')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text('Hesabını silersen ne olur?', style: text.titleLarge),
            const SizedBox(height: 16),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded,
                        size: 20, color: context.baby.accent),
                    const SizedBox(width: 12),
                    Expanded(child: Text(item, style: text.bodyMedium)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _understood,
              onChanged: _deleting
                  ? null
                  : (v) => setState(() => _understood = v ?? false),
              title: const Text('Anladım, hesabımın kalıcı olarak '
                  'silinmesini istiyorum.'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _understood && !_deleting ? _delete : null,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: _deleting
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Text('Hesabımı kalıcı olarak sil'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
