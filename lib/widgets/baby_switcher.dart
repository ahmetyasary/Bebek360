import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../providers/baby_provider.dart';
import '../screens/add_baby_screen.dart';

/// Bebeğin adı; ailede birden çok bebek varsa dokununca seçici açılır.
class BabySwitcher extends StatelessWidget {
  final Baby baby;
  final TextStyle style;
  const BabySwitcher({super.key, required this.baby, required this.style});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BabyProvider>();
    final babies = provider.babies;
    final name = Text(baby.displayName,
        style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    if (babies.length < 2) return name;

    return Semantics(
      button: true,
      label: 'Bebek seç, şu an ${baby.displayName}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showBabyPicker(context, baby),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: name),
            const Icon(Icons.expand_more_rounded),
          ],
        ),
      ),
    );
  }
}

/// Bebek seçici: ailedeki bebekler ve "Bebek ekle".
void showBabyPicker(BuildContext context, Baby baby) {
  final provider = context.read<BabyProvider>();
  final babies = provider.babies;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final b in babies)
            ListTile(
              selected: b.id == baby.id,
              leading: Icon(b.id == baby.id
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded),
              title: Text(b.displayName,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(
                  b.status == BabyStatus.expected ? 'Bekleniyor' : 'Doğdu'),
              onTap: () {
                Navigator.pop(ctx);
                provider.selectBaby(b.id);
              },
            ),
          ListTile(
            leading: const Icon(Icons.add_rounded),
            title: const Text('Bebek ekle'),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AddBabyScreen()));
            },
          ),
        ],
      ),
    ),
  );
}
