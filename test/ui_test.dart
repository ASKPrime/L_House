import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maison/main.dart';
import 'package:maison/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(1280, 800)]) {
    testWidgets('onglets et maison par défaut (${size.width.toInt()} px)', (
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
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Maison'), findsWidgets);
      expect(find.text('TV TCL'), findsOneWidget);
      await tester.tap(find.text('Pièces'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Chambre de ma sœur'), findsOneWidget);
      await tester.tap(find.text('Ordinateurs'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('PC fixe'), findsOneWidget);
      await tester.tap(find.text('PC fixe'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Allumer'), findsOneWidget);
      await tester.tap(find.text('Éclairage'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('LED de la TV'), findsOneWidget);
      await tester.tap(find.text('TV'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('TV du salon'), findsOneWidget);
      store.dispose();
    });
  }
}
