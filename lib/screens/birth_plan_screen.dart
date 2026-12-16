import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/birth_prep.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';

/// Doğum planı: ailenin tercih notu. Eş de görür ve düzenler.
class BirthPlanScreen extends StatefulWidget {
  final Baby baby;
  const BirthPlanScreen({super.key, required this.baby});

  @override
  State<BirthPlanScreen> createState() => _BirthPlanScreenState();
}

class _BirthPlanScreenState extends State<BirthPlanScreen> {
  final _hospital = TextEditingController();
  final _companion = TextEditingController();
  final _notes = TextEditingController();
  bool _skinToSkin = false;
  bool _breastfeedEarly = false;
  bool _partnerCutsCord = false;

  bool _loaded = false;
  bool _exists = false;
  StreamSubscription<(BirthPlan, bool)>? _sub;

  @override
  void initState() {
    super.initState();
    // İlk değeri forma doldur; sonraki uzaktan değişiklikler yazılanı ezmesin.
    _sub =
        context.read<BabyProvider>().birthPlan(widget.baby.id).listen((event) {
      final (plan, exists) = event;
      _exists = exists;
      if (_loaded) return;
      setState(() {
        _loaded = true;
        _hospital.text = plan.hospital;
        _companion.text = plan.companion;
        _notes.text = plan.notes;
        _skinToSkin = plan.skinToSkin;
        _breastfeedEarly = plan.breastfeedEarly;
        _partnerCutsCord = plan.partnerCutsCord;
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _hospital.dispose();
    _companion.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final plan = BirthPlan(
      hospital: _hospital.text,
      companion: _companion.text,
      skinToSkin: _skinToSkin,
      breastfeedEarly: _breastfeedEarly,
      partnerCutsCord: _partnerCutsCord,
      notes: _notes.text,
    );
    final messenger = ScaffoldMessenger.of(context);
    context
        .read<BabyProvider>()
        .saveBirthPlan(widget.baby.id, plan, exists: _exists)
        .catchError((Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Kaydedilemedi. Bağlantını kontrol et.'))));
    _exists = true;
    messenger
        .showSnackBar(const SnackBar(content: Text('Doğum planı kaydedildi')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;

    return Scaffold(
      appBar: AppBar(title: const Text('Doğum planı')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Text(
                  'Tercihlerinizi not edin ve kontrolde hekiminiz ya da '
                  'ebenizle konuşun. Doğumda tıbbi durum gerektirirse ekibin '
                  'kararı önce gelir.',
                  style:
                      TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _hospital,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Doğum yapılacak hastane',
                    prefixIcon: Icon(Icons.local_hospital_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _companion,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Doğumda yanında kim olsun?',
                    prefixIcon: Icon(Icons.people_outline_rounded),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Doğumdan hemen sonra',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: palette.button,
                  title: const Text('Ten tene temas istiyorum'),
                  value: _skinToSkin,
                  onChanged: (v) => setState(() => _skinToSkin = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: palette.button,
                  title: const Text('İlk saatte emzirmek istiyorum'),
                  value: _breastfeedEarly,
                  onChanged: (v) => setState(() => _breastfeedEarly = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: palette.button,
                  title: const Text('Göbek bağını eşim kesmek istiyor'),
                  value: _partnerCutsCord,
                  onChanged: (v) => setState(() => _partnerCutsCord = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notes,
                  minLines: 3,
                  maxLines: 8,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Diğer notlar',
                    alignLabelWithHint: true,
                    hintText: 'Ör. ağrı yönetimi tercihleri, müzik, fotoğraf',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.button,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 52),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _save,
                  child: const Text('Kaydet'),
                ),
              ],
            ),
    );
  }
}
