import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maison/main.dart';
import 'package:maison/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(1280, 800)]) {
    testWidgets('comptes et barre du bas (${size.width.toInt()} px)', (
      tester,
    ) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final store = HomeStore();
      await tester.runAsync(() => store.load());
      await tester.pumpWidget(
        ChangeNotifierProvider.value(value: store, child: const MaisonApp()),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Animation de lancement puis choix du compte
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Qui es-tu ?'), findsOneWidget);
      for (final n in ['Alexis', 'Melanie', 'Solenne', 'Maman', 'Vivien']) {
        expect(find.text(n), findsOneWidget);
      }
      await tester.tap(find.text('Alexis'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      // Barre du bas d'Alexis : PC fixe, MacBook, TV (plus d'onglet Maison)
      expect(find.text('PC fixe'), findsWidgets);
      expect(find.text('MacBook'), findsWidgets);
      expect(find.text('TV'), findsWidgets);
      expect(find.text('Maison'), findsNothing);
      expect(find.text('Partage'), findsOneWidget);
      expect(find.text('Allumer'), findsOneWidget); // bouton blanc du PC fixe
      await tester.tap(find.text('TV').last);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('MacBook').last);
      await tester.pump(const Duration(milliseconds: 500));

      // Changement de compte : Maman a la TV du salon et l'onglet Partage
      await store.selectProfile('maman');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('MacBook'), findsNothing);
      expect(find.text('TV du salon'), findsWidgets);
      expect(find.text('Partage'), findsOneWidget);

      // « Voir tous » depuis la page des comptes
      await store.selectProfile(null);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Voir tous les appareils'), findsOneWidget);
      await tester.tap(find.text('Voir tous les appareils'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text("Chambre d'Alexis"), findsOneWidget);
      expect(find.text('LED de la TV'), findsOneWidget);
      store.dispose();
    });
  }
}
