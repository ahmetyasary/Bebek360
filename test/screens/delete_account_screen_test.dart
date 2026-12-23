import 'package:bebek360/models/family.dart';
import 'package:bebek360/providers/auth_provider.dart';
import 'package:bebek360/providers/family_provider.dart';
import 'package:bebek360/screens/delete_account_screen.dart';
import 'package:bebek360/theme/app_theme.dart';
import 'package:bebek360/theme/baby_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeFamily extends ChangeNotifier implements FamilyProvider {
  _FakeFamily(this.family);
  @override
  final Family? family;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeAuth extends ChangeNotifier implements AuthProvider {
  _FakeAuth({this.fail = false});
  final bool fail;
  int calls = 0;
  @override
  Future<void> deleteAccount() async {
    calls++;
    if (fail) throw Exception('bağlantı yok');
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Family _family(int members) => Family.fromRows({'id': 'f', 'created_by': 'u1'}, [
      {'user_id': 'u1', 'role': 'anne', 'display_name': 'A'},
      if (members > 1) {'user_id': 'u2', 'role': 'baba', 'display_name': 'B'},
    ]);

void main() {
  Future<void> open(WidgetTester t, _FakeAuth auth, Family? family) async {
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<FamilyProvider>.value(
            value: _FakeFamily(family)),
      ],
      child: MaterialApp(
        theme: ThemeData(
            extensions: [BabyColors(BabyPalette.of(BabyTheme.notr))]),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(c).push(MaterialPageRoute(
                builder: (_) => const DeleteAccountScreen())),
            child: const Text('ana ekran'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('ana ekran'));
    await t.pumpAndSettle();
  }

  final button = find.text('Hesabımı kalıcı olarak sil');

  testWidgets('onay verilmeden silinmez, silinince ana ekrana döner',
      (t) async {
    final auth = _FakeAuth();
    await open(t, auth, _family(1));
    expect(find.textContaining('tüm kayıtlar ve fotoğraflar'), findsOneWidget);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(auth.calls, 0);

    await t.tap(find.byType(Checkbox));
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    expect(auth.calls, 1);
    expect(find.text('ana ekran'), findsOneWidget);
  });

  testWidgets('eş varken kayıtların kalacağı yazılır', (t) async {
    await open(t, _FakeAuth(), _family(2));
    expect(find.textContaining('eşinin hesabında kalır'), findsOneWidget);
    expect(find.textContaining('tüm kayıtlar ve fotoğraflar'), findsNothing);
  });

  testWidgets('hata olursa ekranda kalır ve tekrar denenebilir', (t) async {
    final auth = _FakeAuth(fail: true);
    await open(t, auth, null);
    await t.tap(find.byType(Checkbox));
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.textContaining('Hesap silinemedi'), findsOneWidget);
    await t.tap(button);
    await t.pump();
    expect(auth.calls, 2);
  });
}
