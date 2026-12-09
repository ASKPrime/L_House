import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'store.dart';
import 'ui/common.dart';
import 'ui/computer_page.dart';
import 'ui/home_page.dart';
import 'ui/light_page.dart';
import 'ui/profile_page.dart';
import 'ui/tv_remote_page.dart';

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
        brightness: Brightness.dark,
        primaryColor: CupertinoColors.white,
        scaffoldBackgroundColor: CupertinoColors.black,
        barBackgroundColor: Color(0xE6000000),
      ),
      home: const Root(),
    );
  }
}

class Root extends StatelessWidget {
  const Root({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    if (!s.loaded) {
      return const CupertinoPageScaffold(
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    if (s.profile == null) return const ProfilePickerPage();
    // Une clé par compte : changer de compte reconstruit la barre du bas.
    return RootTabs(
      key: ValueKey('${s.profile!.id}:${s.profile!.tabs.join(',')}'),
    );
  }
}

class RootTabs extends StatelessWidget {
  const RootTabs({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.read<HomeStore>();
    final tabs = s.tabDevices;
    if (tabs.isEmpty) return const HomePage();
    return CupertinoTabScaffold(
      tabBar: CupertinoTabBar(
        backgroundColor: const Color(0xE6000000),
        activeColor: CupertinoColors.white,
        inactiveColor: const Color(0xFF636366),
        border: const Border(
          top: BorderSide(color: Color(0xFF1C1C1E), width: 0.5),
        ),
        items: [
          for (final d in tabs)
            BottomNavigationBarItem(icon: Icon(tabIcon(d)), label: d.name),
          const BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.house_fill),
            label: 'Maison',
          ),
        ],
      ),
      tabBuilder: (ctx, i) => CupertinoTabView(
        builder: (_) {
          if (i >= tabs.length) return const HomePage();
          final d = tabs[i];
          return switch (d.kind) {
            DeviceKind.tv => TvRemotePage(deviceId: d.id),
            DeviceKind.light => LightPage(deviceId: d.id),
            DeviceKind.computer => ComputerPage(deviceId: d.id),
          };
        },
      ),
    );
  }
}
