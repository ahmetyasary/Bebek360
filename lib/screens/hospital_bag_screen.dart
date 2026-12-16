import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/birth_prep.dart';
import '../models/family.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';

/// Ortak hastane çantası listesi: anne ve baba birlikte işaretler.
class HospitalBagScreen extends StatefulWidget {
  final Baby baby;
  const HospitalBagScreen({super.key, required this.baby});

  @override
  State<HospitalBagScreen> createState() => _HospitalBagScreenState();
}

class _HospitalBagScreenState extends State<HospitalBagScreen> {
  late final Stream<List<BagItem>> _items;

  @override
  void initState() {
    super.initState();
    _items = context.read<BabyProvider>().bagItems(widget.baby.id);
  }

  BabyProvider get _babies => context.read<BabyProvider>();

  void _guard(Future<void> f) => f.catchError((Object _) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Kaydedilemedi. Bağlantını kontrol et.')));
      });

  Future<void> _addItem() async {
    final result = await showModalBottomSheet<(String, BagCategory)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _AddItemSheet(),
    );
    if (result == null) return;
    _guard(_babies.addBagItem(widget.baby.id, result.$1, result.$2));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;

    return Scaffold(
      appBar: AppBar(title: const Text('Hastane çantası')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: palette.button,
        foregroundColor: Colors.white,
        onPressed: _addItem,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Madde ekle'),
      ),
      body: StreamBuilder<List<BagItem>>(
        stream: _items,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Liste yüklenemedi.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data!;
          if (items.isEmpty) {
            return _Empty(
              onSuggest: () =>
                  _guard(_babies.addSuggestedBagItems(widget.baby.id)),
            );
          }
          final done = items.where((i) => i.checked).length;
          final progress = done / items.length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$done / ${items.length} hazır',
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: progress),
                      duration: AppMotion.slow,
                      curve: AppMotion.curve,
                      builder: (_, p, __) => ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: p,
                          minHeight: 10,
                          color: palette.accent,
                          backgroundColor: AppColors.track,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Eşinle ortak liste; işaretleyen kişi yanında görünür. '
                      'Silmek için maddeyi sola kaydır.',
                      style: text.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              for (final cat in BagCategory.values)
                if (items.any((i) => i.category == cat)) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                    child: Text(cat.label,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final item
                            in items.where((i) => i.category == cat))
                          _ItemTile(
                            key: ValueKey(item.id),
                            item: item,
                            onChanged: (v) {
                              HapticFeedback.selectionClick();
                              _guard(_babies.setBagItemChecked(
                                  widget.baby.id, item.id, v));
                            },
                            onDelete: () => _guard(
                                _babies.deleteBagItem(widget.baby.id, item.id)),
                          ),
                      ],
                    ),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  final BagItem item;
  final ValueChanged<bool> onChanged;
  final VoidCallback onDelete;
  const _ItemTile({
    super.key,
    required this.item,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    return Dismissible(
      key: ValueKey('d-${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        color: scheme.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child:
            Icon(Icons.delete_outline_rounded, color: scheme.onErrorContainer),
      ),
      child: CheckboxListTile(
        value: item.checked,
        onChanged: (v) => onChanged(v ?? false),
        activeColor: palette.button,
        controlAffinity: ListTileControlAffinity.leading,
        title: AnimatedDefaultTextStyle(
          duration: AppMotion.fast,
          style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                decoration: item.checked ? TextDecoration.lineThrough : null,
                color: item.checked ? scheme.onSurfaceVariant : null,
              ),
          child: Text(item.title),
        ),
        secondary: item.checked && item.checkedByRole != null
            ? Text(item.checkedByRole!.label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: item.checkedByRole == ParentRole.baba
                        ? AppColors.sage
                        : palette.deep))
            : null,
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final VoidCallback onSuggest;
  const _Empty({required this.onSuggest});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.luggage_outlined, size: 56, color: palette.deep),
            const SizedBox(height: 16),
            const Text('Çanta listesi boş',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(
              'Önerilen listeyle başlayıp kendinize göre düzenleyebilirsiniz. '
              'Hastanenin istediği belgeleri önceden sormayı unutmayın.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: palette.button,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 52),
                shape: const StadiumBorder(),
              ),
              onPressed: onSuggest,
              icon: const Icon(Icons.playlist_add_rounded),
              label: const Text('Önerilen listeyi ekle'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddItemSheet extends StatefulWidget {
  const _AddItemSheet();

  @override
  State<_AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<_AddItemSheet> {
  final _controller = TextEditingController();
  BagCategory _category = BagCategory.anne;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final t = _controller.text.trim();
    if (t.isEmpty) return;
    Navigator.pop(context, (t, _category));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Madde ekle',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Ne eklensin?'),
            onSubmitted: (_) => _submit(),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in BagCategory.values)
                ChoiceChip(
                  label: Text(c.label),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: palette.button,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 52),
                shape: const StadiumBorder(),
              ),
              onPressed: _submit,
              child: const Text('Ekle'),
            ),
          ),
        ],
      ),
    );
  }
}
