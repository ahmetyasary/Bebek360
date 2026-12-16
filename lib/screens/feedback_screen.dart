import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../providers/family_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/date_time_button.dart';

/// Hata bildirimi ve öneri: feedback/{id} belgesine yazılır (yalnızca
/// oluşturulur, uygulamadan okunmaz; geliştirici Firebase konsolunda görür).
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

enum _Kind { bug, idea }

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _text = TextEditingController();
  _Kind _kind = _Kind.bug;
  bool _withDevice = true;
  bool _sending = false;

  static const _min = 10, _max = 2000;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<String> _deviceLine() async {
    try {
      final info = DeviceInfoPlugin();
      if (Platform.isIOS) {
        final i = await info.iosInfo;
        return '${i.utsname.machine} · iOS ${i.systemVersion}';
      }
      if (Platform.isAndroid) {
        final a = await info.androidInfo;
        return '${a.manufacturer} ${a.model} · Android ${a.version.release}';
      }
    } catch (_) {}
    return Platform.operatingSystem;
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.length < _min) return;
    final family = context.read<FamilyProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _sending = true);
    HapticFeedback.lightImpact();
    try {
      final pkg = await PackageInfo.fromPlatform();
      await FirebaseFirestore.instance.collection('feedback').add({
        'createdBy': family.uid,
        'familyId': family.family?.id,
        'kind': _kind.name,
        'text': text,
        'appVersion': '${pkg.version}+${pkg.buildNumber}',
        if (_withDevice) 'device': await _deviceLine(),
        'createdAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 15));
      messenger.showSnackBar(
          const SnackBar(content: Text('Teşekkürler, bildirimin iletildi')));
      nav.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      messenger.showSnackBar(const SnackBar(
          content: Text('Gönderilemedi. Bağlantını kontrol et.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final len = _text.text.trim().length;
    return Scaffold(
      appBar: AppBar(title: const Text('Hata bildir / öneri')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Wrap(spacing: 8, children: [
            SelectChip(
              label: 'Hata',
              selected: _kind == _Kind.bug,
              onSelected: (_) => setState(() => _kind = _Kind.bug),
            ),
            SelectChip(
              label: 'Öneri',
              selected: _kind == _Kind.idea,
              onSelected: (_) => setState(() => _kind = _Kind.idea),
            ),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            minLines: 5,
            maxLines: 10,
            maxLength: _max,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _kind == _Kind.bug ? 'Ne oldu?' : 'Ne olsun istersin?',
              hintText: _kind == _Kind.bug
                  ? 'Hangi ekranda, ne yaptığında, ne bekliyordun?'
                  : 'Fikrini kısaca yaz',
              alignLabelWithHint: true,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _withDevice,
            onChanged: (v) => setState(() => _withDevice = v),
            title: const Text('Cihaz bilgisini ekle'),
            subtitle: const Text('Telefon modeli ve sistem sürümü'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.button,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 52),
              shape: const StadiumBorder(),
            ),
            onPressed: _sending || len < _min ? null : _send,
            child: Text(_sending ? 'Gönderiliyor' : 'Gönder'),
          ),
          const FootNote('Bildirimde bebeğin kayıtları yer almaz; yalnızca '
              'yazdığın metin, uygulama sürümü ve istersen cihaz bilgisi '
              'gönderilir.'),
        ],
      ),
    );
  }
}
