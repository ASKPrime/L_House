import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maison/main.dart';
import 'package:maison/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(1280, 800)]) {
    testWidgets('comptes et barre du bas (${size.width.toInt()} px)', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final store = HomeStore();
      await tester.runAsync(() => store.load());
      await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const MaisonApp()));
      await tester.pump(const Duration(milliseconds: 300));

      // Choix du compte
      expect(find.text('Qui es-tu ?'), findsOneWidget);
      for (final n in ['Alexis', 'Melanie', 'Solenne', 'Maman', 'Vivien']) {
        expect(find.text(n), findsOneWidget);
      }
      await tester.tap(find.text('Alexis'));
      await tester.pump(const Duration(milliseconds: 500));

      // Barre du bas d'Alexis : PC fixe, MacBook, TV, Maison
      expect(find.text('PC fixe'), findsWidgets);
      expect(find.text('MacBook'), findsWidgets);
      expect(find.text('TV'), findsWidgets);
      expect(find.text('Allumer'), findsOneWidget); // onglet PC fixe ouvert

      await tester.tap(find.text('Maison').last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Salon'), findsOneWidget);
      expect(find.text('TV du salon'), findsOneWidget);

      // Changement de compte : Maman n'a que la TV du salon
      await store.selectProfile('maman');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('MacBook'), findsNothing);
      store.dispose();
    });
  }
}
