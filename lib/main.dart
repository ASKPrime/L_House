import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import 'mac_host.dart';
import 'models.dart';
import 'share.dart';
import 'store.dart';
import 'web_bridge.dart';
import 'ui/common.dart';
import 'ui/computer_page.dart';
import 'ui/home_page.dart';
import 'ui/light_page.dart';
import 'ui/profile_page.dart';
import 'ui/share_page.dart';
import 'ui/splash.dart';
import 'ui/tv_remote_page.dart';
import 'ui/update_dialog.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  startMacHost();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) {
            final store = HomeStore()..load();
            // Web app de l'iPhone : mêmes appareils que l'app (PC et Mac).
            WebBridge.start(store);
            return store;
          },
        ),
        // Créé tout de suite : le téléphone vient chercher ses fichiers même
        // sans ouvrir l'onglet Partage.
        ChangeNotifierProvider(
          lazy: false,
          create: (c) => ShareCenter(c.read<HomeStore>()),
        ),
      ],
      child: const MaisonApp(),
    ),
  );
}

class MaisonApp extends StatelessWidget {
  const MaisonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'L House',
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
        scaffoldBackgroundColor: Color(0xFF0D0D10),
        barBackgroundColor: Color(0xB32C2C30),
      ),
      // Sur Mac, l'app passe sous la barre de titre transparente : on garde
      // de la place pour les boutons rouge/orange/vert.
      builder: (context, child) {
        if (!Platform.isMacOS) return child!;
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            padding: mq.padding.copyWith(top: mq.padding.top + 28),
            viewPadding: mq.viewPadding.copyWith(top: mq.viewPadding.top + 28),
          ),
          child: child!,
        );
      },
      home: const Root(),
    );
  }
}

class Root extends StatefulWidget {
  const Root({super.key});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  bool splash = true;
  bool _checked = false;

  /// Une fois par lancement, après l'animation : nouvelle version ?
  void _checkUpdate() {
    if (_checked) return;
    _checked = true;
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) checkAndPrompt(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: splash || !s.loaded
          ? SplashAnimation(
              key: const ValueKey('splash'),
              onDone: () {
                setState(() => splash = false);
                _checkUpdate();
              },
            )
          : _content(s),
    );
  }

  Widget _content(HomeStore s) {
    if (s.profile == null) return const ProfilePickerPage();
    // Une clé par compte : changer de compte reconstruit la barre du bas.
    return RootTabs(
      key: ValueKey('${s.profile!.id}:${s.profile!.tabs.join(',')}'),
    );
  }
}

Widget _pageFor(Device d) => switch (d.kind) {
  DeviceKind.tv => TvRemotePage(deviceId: d.id),
  DeviceKind.light => LightPage(deviceId: d.id),
  DeviceKind.computer => ComputerPage(deviceId: d.id),
};

class RootTabs extends StatelessWidget {
  const RootTabs({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.read<HomeStore>();
    final tabs = s.tabDevices;
    if (tabs.isEmpty) return const HomePage();
    return CupertinoTabScaffold(
      backgroundColor: const Color(0x00000000),
      tabBar: CupertinoTabBar(
        // Verre dépoli sur le dégradé, sans bande noire.
        backgroundColor: const Color(0x00000000),
        activeColor: CupertinoColors.white,
        inactiveColor: const Color(0xFF636366),
        border: const Border(
          top: BorderSide(color: Color(0x1FFFFFFF), width: 0.5),
        ),
        items: [
          for (final d in tabs)
            BottomNavigationBarItem(icon: Icon(tabIcon(d)), label: d.name),
          const BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.arrow_up_arrow_down_circle),
            label: 'Partage',
          ),
        ],
      ),
      tabBuilder: (ctx, i) => CupertinoTabView(
        builder: (_) =>
            i < tabs.length ? _pageFor(tabs[i]) : const SharePage(),
      ),
    );
  }
}
