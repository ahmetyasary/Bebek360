import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/baby.dart';
import '../models/food_trial.dart';
import '../providers/baby_provider.dart';
import '../theme/app_theme.dart';
import '../theme/baby_palette.dart';
import '../widgets/date_time_button.dart';
import '../widgets/stagger_in.dart';
import 'baby_today_screen.dart' show RoleChip, hm;

/// Ek gıda ve alerji: besin denemeleri (kaka, cilt, duygu durumu), besin
/// bazında özet, alerji işareti ve temel listede ilerleme.
class FoodTrialsScreen extends StatefulWidget {
  const FoodTrialsScreen({super.key});

  @override
  State<FoodTrialsScreen> createState() => _FoodTrialsScreenState();
}

class _FoodTrialsScreenState extends State<FoodTrialsScreen> {
  String? _babyId;
  Stream<List<FoodTrial>>? _trials;
  Stream<Map<String, String>>? _allergies;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<BabyProvider>().selectedBaby?.id;
    if (id == _babyId) return;
    _babyId = id;
    final p = context.read<BabyProvider>();
    _trials = id == null ? null : p.foodTrials(id);
    _allergies = id == null ? null : p.foodAllergies(id);
  }

  void _add(Baby baby, {String? food}) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => _AddTrialSheet(baby: baby, food: food),
      );

  void _openFood(Baby baby, FoodSummary f) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => _FoodSheet(
          baby: baby,
          foodKey: f.key,
          allergies: context.read<BabyProvider>().foodAllergies(baby.id),
          onRetry: (name) => _add(baby, food: name),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final baby = context.watch<BabyProvider>().selectedBaby;
    if (baby == null || _trials == null) {
      return const Center(child: Text('Önce bebek ekleyin'));
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: context.baby.button,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        onPressed: () => _add(baby),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Besin dene',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      ),
      body: StreamBuilder<List<FoodTrial>>(
        stream: _trials,
        builder: (context, trialSnap) => StreamBuilder<Map<String, String>>(
          stream: _allergies,
          builder: (context, allergySnap) {
            if (trialSnap.hasError || allergySnap.hasError) {
              return const Center(child: Text('Kayıtlar yüklenemedi'));
            }
            final trials = trialSnap.data;
            final allergies = allergySnap.data;
            if (trials == null || allergies == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final foods = summarizeFoods(trials, allergies);
            return _body(baby, foods);
          },
        ),
      ),
    );
  }

  Widget _body(Baby baby, List<FoodSummary> foods) {
    final birth = baby.birthDate;
    final ageDays =
        birth == null ? null : DateTime.now().difference(birth).inDays;
    final months = ageDays == null ? null : (ageDays / 30.4375).floor();
    final children = <Widget>[
      if (months != null && months < kComplementaryStartMonths)
        _InfoCard(
          text: '${baby.name.isEmpty ? 'Bebeğin' : baby.name} '
              '${months == 0 ? '$ageDays günlük' : '$months aylık'}. '
              'Sağlık Bakanlığı ve DSÖ ilk 6 ay yalnızca anne sütü, ek '
              'besinlere 6. ayda başlamayı önerir. Başlama zamanını '
              'doktorunla konuş.',
        ),
      _ProgressCard(foods: foods),
      if (foods.isEmpty)
        const _EmptyCard()
      else
        _FoodList(foods: foods, onTap: (f) => _openFood(baby, f)),
      const FootNote(
          'Uygulama tepkileri değerlendirmez, yalnızca gördüğünü kaydeder. '
          'Kaka ya da cilt işareti girilen deneme "tepki görüldü" sayılır. '
          'Tepki gördüğünde doktoruna danış. Kaynak: $kFoodSource.'),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      children: [
        for (var i = 0; i < children.length; i++)
          StaggerIn(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: children[i],
            ),
          ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String text;
  const _InfoCard({required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.tint,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: palette.deep),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style:
                    TextStyle(fontSize: 14, height: 1.45, color: palette.deep)),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final List<FoodSummary> foods;
  const _ProgressCard({required this.foods});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = commonFoodProgress(foods);
    final ratio = p.total == 0 ? 0.0 : p.tried / p.total;
    int count(FoodStatus s) => foods.where((f) => f.status == s).length;
    final tried = foods.where((f) => f.trials.isNotEmpty).length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${p.tried}',
                  style: const TextStyle(
                      fontSize: 34, fontWeight: FontWeight.w900, height: 1)),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 3),
                child: Text('/ ${p.total}',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurfaceVariant)),
              ),
              const Spacer(),
              Text('%${(ratio * 100).round()}',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: palette.accent)),
            ],
          ),
          const SizedBox(height: 4),
          Text('temel listedeki besin denendi',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(end: ratio),
            duration: AppMotion.slow,
            curve: AppMotion.curve,
            builder: (_, v, __) => ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 8,
                color: palette.accent,
                backgroundColor:
                    dark ? scheme.surfaceContainerHighest : palette.tint,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusChip(
                  status: FoodStatus.ok,
                  text: 'Tepki yok ${count(FoodStatus.ok)}'),
              _StatusChip(
                  status: FoodStatus.reaction,
                  text: 'Tepki ${count(FoodStatus.reaction)}'),
              _StatusChip(
                  status: FoodStatus.allergy,
                  text: 'Alerji ${count(FoodStatus.allergy)}'),
            ],
          ),
          if (tried > p.tried) ...[
            const SizedBox(height: 10),
            Text('Listede olmayan ${tried - p.tried} besin de denendi.',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final FoodStatus status;
  final String? text;
  const _StatusChip({required this.status, this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.baby;
    final (bg, fg) = switch (status) {
      FoodStatus.ok => (AppColors.sageTint, AppColors.sage),
      FoodStatus.reaction => (palette.tint, palette.deep),
      FoodStatus.allergy => (scheme.errorContainer, scheme.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text ?? status.label,
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        'Henüz besin denenmedi. "Besin dene" ile ilk besini ve sonrasında '
        'gördüklerini (kaka, cilt, duygu durumu) kaydedebilirsin; eşin de '
        'anında görür.',
        style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
      ),
    );
  }
}

class _FoodList extends StatelessWidget {
  final List<FoodSummary> foods;
  final ValueChanged<FoodSummary> onTap;
  const _FoodList({required this.foods, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final loc = MaterialLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 4),
            child: Text('BESİNLER',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: AppColors.muted)),
          ),
          for (var i = 0; i < foods.length; i++) ...[
            ListTile(
              minTileHeight: 60,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(foods[i].name,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800)),
              subtitle: Text(
                  foods[i].trials.isEmpty
                      ? 'Denenmedi'
                      : '${foods[i].days}. gün · son '
                          '${loc.formatShortMonthDay(foods[i].lastAt!)}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant)),
              trailing: _StatusChip(status: foods[i].status),
              onTap: () => onTap(foods[i]),
            ),
            if (i < foods.length - 1)
              Divider(height: 1, color: scheme.outlineVariant),
          ],
        ],
      ),
    );
  }
}

/// Bir besinin ayrıntısı: denemeler, alerji işareti, yeniden dene.
class _FoodSheet extends StatelessWidget {
  final Baby baby;
  final String foodKey;
  final Stream<Map<String, String>> allergies;
  final ValueChanged<String> onRetry;

  const _FoodSheet({
    required this.baby,
    required this.foodKey,
    required this.allergies,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    // Sayfa açıkken eşin girdiği deneme de görünsün: yeni dinleyici.
    final p = context.read<BabyProvider>();
    return StreamBuilder<List<FoodTrial>>(
      stream: p.foodTrials(baby.id),
      builder: (context, t) => StreamBuilder<Map<String, String>>(
        stream: allergies,
        builder: (context, a) {
          if (t.data == null || a.data == null) {
            return const SizedBox(
                height: 200, child: Center(child: CircularProgressIndicator()));
          }
          final f = summarizeFoods(t.data!, a.data!)
              .where((s) => s.key == foodKey)
              .firstOrNull;
          if (f == null) {
            return const SizedBox(
                height: 120, child: Center(child: Text('Kayıt kalmadı')));
          }
          return _content(context, f);
        },
      ),
    );
  }

  Widget _content(BuildContext context, FoodSummary f) {
    final scheme = Theme.of(context).colorScheme;
    final loc = MaterialLocalizations.of(context);
    final palette = context.baby;
    final p = context.read<BabyProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final isAllergy = f.status == FoodStatus.allergy;

    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Row(
              children: [
                Expanded(child: SheetTitle(f.name)),
                _StatusChip(status: f.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
                f.trials.isEmpty
                    ? 'Henüz denenmedi'
                    : '${f.trials.length} deneme, ${f.days} farklı gün',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: isAllergy,
              title: const Text('Alerji olarak işaretle',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              subtitle: const Text(
                  'Doktor tanısı ya da sizin kararınız. Uygulama tanı koymaz.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              onChanged: (v) {
                HapticFeedback.selectionClick();
                p.setFoodAllergy(baby.id, f.name, v).catchError((Object _) =>
                    messenger.showSnackBar(const SnackBar(
                        content:
                            Text('Kaydedilemedi. Bağlantını kontrol et.'))));
              },
            ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: const StadiumBorder()),
              onPressed: () {
                Navigator.of(context).pop();
                onRetry(f.name);
              },
              icon: const Icon(Icons.replay_rounded),
              label: Text('${f.name} yeniden dene'),
            ),
            if (f.trials.isNotEmpty) const FieldLabel('Denemeler'),
            for (final t in f.trials)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                        t.hasReaction
                            ? Icons.error_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        color: t.hasReaction ? palette.deep : AppColors.sage),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              '${loc.formatShortMonthDay(t.time)} · ${hm(t.time)}',
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w800)),
                          Text(
                              [
                                t.signsLine.isEmpty
                                    ? 'İşaret girilmedi'
                                    : t.signsLine,
                                if (t.note != null) t.note!,
                              ].join(' · '),
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    if (t.createdByRole != null)
                      RoleChip(role: t.createdByRole!),
                    IconButton(
                      tooltip: 'Sil',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        final ok = await confirmDelete(
                            context,
                            'Deneme silinsin mi?',
                            '${t.food}, ${loc.formatShortMonthDay(t.time)} ${hm(t.time)}');
                        if (!ok) return;
                        p.deleteFoodTrial(baby.id, t.id).catchError(
                            (Object _) => messenger.showSnackBar(const SnackBar(
                                content: Text(
                                    'Silinemedi. Bağlantını kontrol et.'))));
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Besin dene": besin seçimi + kaka / cilt / duygu durumu + not.
class _AddTrialSheet extends StatefulWidget {
  final Baby baby;
  final String? food;
  const _AddTrialSheet({required this.baby, this.food});

  @override
  State<_AddTrialSheet> createState() => _AddTrialSheetState();
}

class _AddTrialSheetState extends State<_AddTrialSheet> {
  late final _custom = TextEditingController(
      text: widget.food != null &&
              !kCommonFoodList.map(foodKey).contains(foodKey(widget.food!))
          ? widget.food
          : '');
  late String? _picked = widget.food != null &&
          kCommonFoodList.map(foodKey).contains(foodKey(widget.food!))
      ? kCommonFoodList.firstWhere((f) => foodKey(f) == foodKey(widget.food!))
      : null;
  final _note = TextEditingController();
  DateTime _time = DateTime.now();
  final _stool = <StoolSign>{};
  final _skin = <SkinSign>{};
  MoodSign? _mood;

  @override
  void dispose() {
    _custom.dispose();
    _note.dispose();
    super.dispose();
  }

  String? get _food {
    final c = _custom.text.trim();
    if (c.isNotEmpty) return foodDisplayName(c);
    return _picked;
  }

  void _save() {
    final food = _food;
    if (food == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Bir besin seçin')));
      return;
    }
    HapticFeedback.lightImpact();
    final messenger = ScaffoldMessenger.of(context);
    context
        .read<BabyProvider>()
        .logFoodTrial(
            widget.baby.id,
            FoodTrial(
              id: '',
              food: food,
              time: _time,
              stool: {..._stool},
              skin: {..._skin},
              mood: _mood,
              note: _note.text,
            ))
        .catchError((Object _) => messenger.showSnackBar(const SnackBar(
            content: Text('Kaydedilemedi. Bağlantını kontrol et.'))));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.baby;
    final birth = widget.baby.birthDate ?? DateTime(2000);

    Widget chips<T>(Iterable<T> values, String Function(T) label,
            bool Function(T) selected, void Function(T, bool) onSel) =>
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in values)
              SelectChip(
                label: label(v),
                selected: selected(v),
                onSelected: (s) => setState(() => onSel(v, s)),
              ),
          ],
        );

    return FormSheet(
      button: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: palette.button,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          shape: const StadiumBorder(),
        ),
        onPressed: _save,
        child: Text(_food == null ? 'Kaydet' : '$_food kaydet'),
      ),
      children: [
        const SheetTitle('Besin dene'),
        const SizedBox(height: 12),
        DateTimeButton(
          value: _time,
          firstDate: birth,
          onChanged: (t) => setState(() => _time = t),
        ),
        for (final group in kCommonFoods.entries) ...[
          FieldLabel(group.key),
          chips<String>(
            group.value,
            (f) => f,
            (f) => _picked == f && _custom.text.trim().isEmpty,
            (f, s) {
              _picked = s ? f : null;
              if (s) _custom.clear();
            },
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _custom,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Listede yoksa besin adı',
            prefixIcon: Icon(Icons.edit_outlined),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const FieldLabel('Kaka', hint: 'gördüysen işaretle'),
        chips<StoolSign>(StoolSign.values, (s) => s.label, _stool.contains,
            (s, on) => on ? _stool.add(s) : _stool.remove(s)),
        const FieldLabel('Cilt'),
        chips<SkinSign>(SkinSign.values, (s) => s.label, _skin.contains,
            (s, on) => on ? _skin.add(s) : _skin.remove(s)),
        const FieldLabel('Duygu durumu'),
        chips<MoodSign>(MoodSign.values, (m) => m.label, (m) => _mood == m,
            (m, on) => _mood = on ? m : null),
        const SizedBox(height: 14),
        TextField(
          controller: _note,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)'),
        ),
        const SizedBox(height: 10),
        Text(
          'Sonradan bir şey görürsen aynı besin için yeni bir kayıt '
          'girebilirsin.',
          style: TextStyle(
              fontSize: 12,
              height: 1.45,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
