import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'store.dart';
import 'ui/home_page.dart';
import 'ui/kind_list_page.dart';
import 'ui/rooms_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => HomeStore()..load(),
      child: const MaisonApp(),
    ),
  );
}

class MaisonApp extends StatelessWidget {
  const MaisonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Maison',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: const [
        GlobalCupertinoLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      theme: const CupertinoThemeData(
        primaryColor: CupertinoColors.systemOrange,
      ),
      home: const RootTabs(),
    );
  }
}

class RootTabs extends StatelessWidget {
  const RootTabs({super.key});

  @override
  Widget build(BuildContext context) {
    final loaded = context.select<HomeStore, bool>((s) => s.loaded);
    if (!loaded) {
      return const CupertinoPageScaffold(
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    return CupertinoTabScaffold(
      tabBar: CupertinoTabBar(
        items: const [
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.house_fill),
            label: 'Maison',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.square_grid_2x2_fill),
            label: 'Pièces',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.tv_fill),
            label: 'TV',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.lightbulb_fill),
            label: 'Éclairage',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.desktopcomputer),
            label: 'Ordinateurs',
          ),
        ],
      ),
      tabBuilder: (ctx, i) => CupertinoTabView(
        builder: (_) => switch (i) {
          0 => const HomePage(),
          1 => const RoomsPage(),
          2 => const KindListPage(kind: DeviceKind.tv, title: 'Télévisions'),
          3 => const KindListPage(kind: DeviceKind.light, title: 'Éclairage'),
          _ => const KindListPage(
            kind: DeviceKind.computer,
            title: 'Ordinateurs',
          ),
        },
      ),
    );
  }
}
