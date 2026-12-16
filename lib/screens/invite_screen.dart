import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../models/family.dart';
import '../providers/family_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';

/// "Eşini davet et": davet kodu, QR ve paylaş. Altta aile üyeleri.
///
/// Not: Tıklanınca uygulamayı açan davet linki için deep link (App Links /
/// Universal Links) kurulumu gerekiyor; o gelene kadar kod paylaşılıyor.
/// QR şimdilik yalnızca kodu içeriyor (uygulama içi tarayıcı ileride).
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  late Future<FamilyInvite> _invite;

  @override
  void initState() {
    super.initState();
    _invite = context.read<FamilyProvider>().ensureInvite();
  }

  void _regenerate() => setState(() {
        _invite = context.read<FamilyProvider>().ensureInvite(forceNew: true);
      });

  void _copy(String code) {
    Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Kod kopyalandı')));
  }

  void _share(FamilyInvite inv) => SharePlus.instance.share(ShareParams(
        text: 'Bebek360\'ta ailemize katıl. Uygulamada "Koda katıl" '
            'seçip bu kodu gir: ${InviteCode.pretty(inv.code)}',
      ));

  @override
  Widget build(BuildContext context) {
    final family = context.watch<FamilyProvider>().family;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final baby = context.baby.palette;

    return Scaffold(
      appBar: AppBar(title: const Text('Eşini davet et')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          FutureBuilder<FamilyInvite>(
            future: _invite,
            builder: (context, snap) {
              if (snap.hasError) {
                return _Card(
                  child: Column(children: [
                    Text('Kod oluşturulamadı: ${snap.error}',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    TextButton(
                        onPressed: _regenerate,
                        child: const Text('Tekrar dene')),
                  ]),
                );
              }
              final inv = snap.data;
              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: inv == null
                    ? const SizedBox(
                        height: 360,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _Card(
                        key: ValueKey(inv.code),
                        child: Column(
                          children: [
                            Text('Davet kodun',
                                style: text.titleSmall?.copyWith(
                                    fontSize: 15, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 8),
                            Semantics(
                              label:
                                  'Davet kodu ${inv.code.split('').join(' ')}',
                              child: Text(
                                InviteCode.pretty(inv.code),
                                style: text.displaySmall?.copyWith(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 6,
                                  color: baby.deep,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                // QR her temada okunabilsin diye beyaz zemin.
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: QrImageView(
                                data: inv.code,
                                size: 168,
                                eyeStyle: QrEyeStyle(
                                    eyeShape: QrEyeShape.square,
                                    color: baby.deep),
                                dataModuleStyle: QrDataModuleStyle(
                                    dataModuleShape: QrDataModuleShape.square,
                                    color: baby.deep),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Son geçerlilik: ${MaterialLocalizations.of(context).formatFullDate(inv.expiresAt)}',
                              style: text.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(48),
                                      shape: const StadiumBorder(),
                                    ),
                                    onPressed: () => _copy(inv.code),
                                    icon: const Icon(Icons.copy_rounded),
                                    label: const Text('Kopyala'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size.fromHeight(48),
                                      backgroundColor: baby.button,
                                      foregroundColor: Colors.white,
                                      shape: const StadiumBorder(),
                                    ),
                                    onPressed: () => _share(inv),
                                    icon: const Icon(Icons.ios_share_rounded),
                                    label: const Text('Paylaş'),
                                  ),
                                ),
                              ],
                            ),
                            TextButton(
                              onPressed: _regenerate,
                              child: const Text('Yeni kod oluştur'),
                            ),
                          ],
                        ),
                      ),
              );
            },
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text('Aile üyeleri',
                style: text.titleSmall
                    ?.copyWith(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          if (family != null)
            for (final m in family.members.values)
              _MemberTile(
                  member: m, isMe: m.uid == context.read<FamilyProvider>().uid),
          if (family != null && !family.hasPartner)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Text(
                'Eşin kodu girdiğinde burada görünecek.',
                style: text.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );
}

class _MemberTile extends StatelessWidget {
  final FamilyMember member;
  final bool isMe;
  const _MemberTile({required this.member, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final baby = context.baby.palette;
    final isAnne = member.role == ParentRole.anne;
    // CLAUDE.md: "Anne" etiketi açık vurgu tonu, "Baba" etiketi adaçayı.
    final chipBg = isAnne ? baby.tint : AppColors.sageTint;
    final chipFg = isAnne ? baby.deep : AppColors.sage;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        backgroundColor: chipBg,
        child: Icon(Icons.person_outline, color: chipFg),
      ),
      title: Text(
        member.displayName.isEmpty ? member.role.label : member.displayName,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: isMe ? const Text('Sen') : null,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: chipBg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(member.role.label,
            style: TextStyle(
                color: chipFg, fontWeight: FontWeight.w800, fontSize: 12)),
      ),
    );
  }
}
