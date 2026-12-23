import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/family.dart';
import '../providers/baby_provider.dart';
import '../widgets/section_card.dart';
import '../providers/reminder_provider.dart';
import '../providers/family_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';
import 'add_baby_screen.dart';
import 'feedback_screen.dart';
import 'invite_screen.dart';
import 'settings_screen.dart';

/// Aile sekmesi: üyeler, eş daveti, bebek ve ayarlar.
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  /// Kurucu eşi çıkarır ya da kurucu olmayan üye ayrılır.
  Future<void> _remove(BuildContext context, FamilyMember m,
      {required bool self}) async {
    final name = m.displayName.isEmpty ? m.role.label : m.displayName;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(self ? 'Aileden ayrılınsın mı?' : '$name çıkarılsın mı?'),
        content: Text(self
            ? 'Bebeğin kayıtlarını artık göremezsin. Kayıtlar silinmez, '
                'ailede kalır. Yeniden katılmak için yeni bir davet kodu '
                'gerekir.'
            : '$name bebeğin kayıtlarını artık göremez. Kayıtlar silinmez. '
                'Geçerli davet kodu da iptal edilir; yeniden katılması için '
                'yeni kod gerekir.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(self ? 'Ayrıl' : 'Çıkar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<FamilyProvider>().removeMember(m.uid);
      if (!self) {
        messenger.showSnackBar(SnackBar(content: Text('$name çıkarıldı')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(e is FamilyException
              ? e.message
              : 'Yapılamadı. Bağlantını kontrol et.')));
    }
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final familyProvider = context.watch<FamilyProvider>();
    final family = familyProvider.family;
    final myUid = familyProvider.uid;
    final babyProvider = context.watch<BabyProvider>();
    final babies = babyProvider.babies;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;

    final members = family?.members.values.toList() ?? <FamilyMember>[];
    // Önce ben, sonra katılma sırası.
    members.sort((a, b) {
      if (a.uid == myUid) return -1;
      if (b.uid == myUid) return 1;
      return (a.joinedAt ?? DateTime(0)).compareTo(b.joinedAt ?? DateTime(0));
    });
    final hasPartner = family?.hasPartner ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Aile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _Hero(members: members, hasPartner: hasPartner),
          const SizedBox(height: 12),
          if (!hasPartner)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: palette.button,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 56),
                shape: const StadiumBorder(),
              ),
              onPressed: () => _push(context, const InviteScreen()),
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('Eşini davet et'),
            ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'ÜYELER',
            children: [
              for (final m in members)
                ListTile(
                  minTileHeight: 60,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: _Avatar(member: m, size: 40),
                  title: Text(
                    m.displayName.isEmpty ? m.role.label : m.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(m.role.label),
                  trailing: m.uid != myUid && family?.createdBy == myUid
                      ? IconButton(
                          tooltip: 'Aileden çıkar',
                          icon: Icon(Icons.person_remove_outlined,
                              color: scheme.onSurfaceVariant),
                          onPressed: () => _remove(context, m, self: false),
                        )
                      : m.uid == myUid
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: palette.tint,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text('Sen',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: palette.deep)),
                            )
                          : null,
                ),
              if (hasPartner)
                ListTile(
                  minTileHeight: 52,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(Icons.qr_code_2_rounded,
                      color: scheme.onSurfaceVariant),
                  title: const Text('Davet kodu'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _push(context, const InviteScreen()),
                ),
              if (family != null &&
                  myUid != null &&
                  family.createdBy != myUid &&
                  family.members[myUid] != null)
                ListTile(
                  minTileHeight: 52,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(Icons.logout_rounded, color: scheme.error),
                  title: Text('Aileden ayrıl',
                      style: TextStyle(color: scheme.error)),
                  onTap: () =>
                      _remove(context, family.members[myUid]!, self: true),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: babies.length > 1 ? 'BEBEKLER' : 'BEBEK',
            children: [
              for (final b in babies)
                ListTile(
                  minTileHeight: 60,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: CircleAvatar(
                    backgroundColor: palette.tint,
                    child: Icon(Icons.child_friendly_outlined,
                        color: palette.deep),
                  ),
                  title: Text(b.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(_babyLine(context, b)),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _push(context, AddBabyScreen(baby: b)),
                ),
              ListTile(
                minTileHeight: 52,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading:
                    Icon(Icons.add_rounded, color: scheme.onSurfaceVariant),
                title: const Text('Bebek ekle'),
                subtitle: const Text('İkiz ya da kardeş için'),
                onTap: () => _push(context, const AddBabyScreen()),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'UYGULAMA',
            children: [
              const _ReminderTile(),
              ListTile(
                minTileHeight: 52,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Ayarlar'),
                subtitle: const Text('Tema, bebek teması, dil, hesap'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _push(
                  context,
                  Scaffold(
                    appBar: AppBar(title: const Text('Ayarlar')),
                    body: const SettingsScreen(),
                  ),
                ),
              ),
              ListTile(
                minTileHeight: 52,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const Icon(Icons.bug_report_outlined),
                title: const Text('Hata bildir / öneri'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _push(context, const FeedbackScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _babyLine(BuildContext context, Baby baby) {
    final loc = MaterialLocalizations.of(context);
    if (baby.isExpected) {
      final ga = baby.gestationalAge();
      return [
        if (ga != null) '${ga.weeks}. hafta',
        if (baby.dueDate != null)
          'TDT ${loc.formatShortMonthDay(baby.dueDate!)}',
        baby.gender.label,
      ].join(' · ');
    }
    return [
      if (baby.birthDate != null)
        'Doğum ${loc.formatMediumDate(baby.birthDate!)}',
      baby.gender.label,
    ].join(' · ');
  }
}

/// Üyeler yan yana, araları kesikli çizgi ve kalp; eş yoksa "?" yeri.
class _Hero extends StatelessWidget {
  final List<FamilyMember> members;
  final bool hasPartner;
  const _Hero({required this.members, required this.hasPartner});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final shown = members.take(2).toList();

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (shown.isNotEmpty) _Avatar(member: shown[0], size: 84),
              Expanded(
                child: Column(
                  children: [
                    Icon(Icons.favorite_rounded,
                        color: palette.accent, size: 22),
                    const SizedBox(height: 6),
                    Container(height: 2, color: AppColors.track),
                  ],
                ),
              ),
              if (shown.length > 1)
                _Avatar(member: shown[1], size: 84)
              else
                Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.sageTint,
                  ),
                  child: const Text('?',
                      style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          color: AppColors.sage)),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            hasPartner
                ? 'Birlikte takip ediyorsunuz'
                : 'Bu yolculuğu birlikte takip edin',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w900, height: 1.2),
          ),
          const SizedBox(height: 6),
          Text(
            hasPartner
                ? 'Kayıtlar ikinizin telefonunda anında görünür; her kaydın '
                    'yanında kimin girdiği yazar.'
                : 'Eşin katıldığında kontroller, tekme ve kasılma kayıtları, '
                    'doğumdan sonra da beslenme, bez ve uyku ikinizde görünür.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final FamilyMember member;
  final double size;
  const _Avatar({required this.member, required this.size});

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final anne = member.role == ParentRole.anne;
    final name =
        member.displayName.isEmpty ? member.role.label : member.displayName;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: anne ? palette.tint : AppColors.sageTint,
      ),
      child: Text(
        name.characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w900,
          color: anne ? palette.deep : AppColors.sage,
        ),
      ),
    );
  }
}

/// Bu cihazda aşı ve gebelik takvimi bildirimleri.
class _ReminderTile extends StatelessWidget {
  const _ReminderTile();

  @override
  Widget build(BuildContext context) {
    final reminders = context.watch<ReminderProvider>();
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      secondary: const Icon(Icons.notifications_outlined),
      title: const Text('Hatırlatmalar'),
      subtitle: Text([
        if (reminders.enabled && reminders.scheduledCount != null)
          '${reminders.scheduledCount} hatırlatma kurulu.',
        'Aşıdan 3 gün önce ve aşı günü, gebelik kontrol dönemlerinin '
            'başında saat 10:00. Yalnız bu telefonda.',
      ].join(' ')),
      value: reminders.enabled,
      onChanged: (on) async {
        final messenger = ScaffoldMessenger.of(context);
        if (!on) {
          await reminders.disable();
          return;
        }
        final ok = await reminders.enable();
        if (!ok) {
          messenger.showSnackBar(const SnackBar(
              content: Text(
                  'Bildirim izni verilmedi. Telefon ayarlarından açabilirsiniz.')));
        }
      },
    );
  }
}
