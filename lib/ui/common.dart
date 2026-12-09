import 'theme.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../net/govee.dart';
import '../store.dart';

const roomIcons = <String, IconData>{
  'bed': CupertinoIcons.bed_double_fill,
  'sofa': CupertinoIcons.tv_fill,
  'desk': CupertinoIcons.desktopcomputer,
  'kitchen': CupertinoIcons.flame_fill,
  'bath': CupertinoIcons.drop_fill,
  'garden': CupertinoIcons.tree,
  'game': CupertinoIcons.game_controller_solid,
  'house': CupertinoIcons.house_fill,
};

IconData roomIcon(Room r) => roomIcons[r.icon] ?? CupertinoIcons.house_fill;

IconData tabIcon(Device d) => switch (d.kind) {
  DeviceKind.computer =>
    d.model.toLowerCase().contains('mac')
        ? CupertinoIcons.device_laptop
        : CupertinoIcons.desktopcomputer,
  DeviceKind.tv => CupertinoIcons.tv_fill,
  DeviceKind.light => CupertinoIcons.lightbulb_fill,
};

IconData kindIcon(DeviceKind k) => switch (k) {
  DeviceKind.computer => CupertinoIcons.desktopcomputer,
  DeviceKind.tv => CupertinoIcons.tv,
  DeviceKind.light => CupertinoIcons.lightbulb_fill,
};

Color kindColor(DeviceKind k) => switch (k) {
  DeviceKind.computer => CupertinoColors.systemIndigo,
  DeviceKind.tv => CupertinoColors.systemBlue,
  DeviceKind.light => CupertinoColors.systemYellow,
};

void haptic() => HapticFeedback.selectionClick();

String statusText(HomeStore s, Device d) {
  if (d.ip.isEmpty) {
    return d.kind == DeviceKind.computer && d.mac.isEmpty
        ? 'À configurer'
        : 'Adresse IP à renseigner';
  }
  final st = s.status[d.id] ?? OnlineStatus.unknown;
  if (st == OnlineStatus.unknown) return 'Recherche…';
  switch (d.kind) {
    case DeviceKind.light:
      if (st == OnlineStatus.offline) return 'Injoignable';
      final l = s.lightState(d);
      return l.on ? 'Allumée · ${l.brightness} %' : 'Éteinte';
    case DeviceKind.tv:
      if (st == OnlineStatus.offline) return 'Hors ligne';
      final t = s.tvState(d);
      if (t.isOn == false) return 'En veille';
      if (t.volume != null) return 'Allumée · volume ${t.volume}';
      return d.paired ? 'Disponible' : 'À associer';
    case DeviceKind.computer:
      if (st != OnlineStatus.online) {
        return s.pcSleeping.contains(d.id)
            ? 'En veille'
            : 'Éteint ou en veille';
      }
      return s.pcLocked[d.id] == true ? 'Verrouillé' : 'Allumé';
  }
}

bool isActive(HomeStore s, Device d) {
  if (s.status[d.id] != OnlineStatus.online) return false;
  return switch (d.kind) {
    DeviceKind.light => s.lightState(d).on,
    DeviceKind.tv => s.tvState(d).isOn ?? true,
    DeviceKind.computer => true,
  };
}

Color lightColor(GoveeState l) {
  if (l.kelvin > 0) {
    final t = ((l.kelvin - 2000) / 7000).clamp(0.0, 1.0);
    return Color.lerp(const Color(0xFFFFB55C), const Color(0xFFDCEBFF), t)!;
  }
  return Color.fromARGB(255, l.r, l.g, l.b);
}

/// Tuile carrée façon app Maison d'Apple.
class DeviceTile extends StatelessWidget {
  final Device device;
  final VoidCallback onOpen;
  const DeviceTile({super.key, required this.device, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<HomeStore>();
    final active = isActive(s, device);
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    Color accent = kindColor(device.kind);
    if (device.kind == DeviceKind.light && active) {
      accent = lightColor(s.lightState(device));
    }
    final bg = active
        ? (dark ? kSurfaceHi : CupertinoColors.white)
        : (dark ? kSurface : const Color(0xFFE9E9EE));
    final room = s.room(device.roomId);

    return GestureDetector(
      onTap: () {
        haptic();
        if (device.kind == DeviceKind.light &&
            device.ip.isNotEmpty &&
            s.status[device.id] == OnlineStatus.online) {
          s.setLight(device, on: !s.lightState(device).on);
        } else {
          onOpen();
        }
      },
      onLongPress: onOpen,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: active && !dark
              ? [
                  BoxShadow(
                    color: const Color(0x14000000),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active
                        ? accent.withValues(alpha: 0.18)
                        : CupertinoColors.systemGrey.withValues(alpha: 0.15),
                  ),
                  child: Icon(
                    kindIcon(device.kind),
                    size: 21,
                    color: active ? accent : CupertinoColors.systemGrey,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onOpen,
                  behavior: HitTestBehavior.opaque,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      CupertinoIcons.chevron_right,
                      size: 15,
                      color: CupertinoColors.systemGrey2,
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              device.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              room == null
                  ? statusText(s, device)
                  : '${room.name} · ${statusText(s, device)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TileGrid extends StatelessWidget {
  final List<Device> devices;
  final void Function(Device) onOpen;
  const TileGrid({super.key, required this.devices, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 190,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 150,
        ),
        delegate: SliverChildBuilderDelegate(
          (ctx, i) =>
              DeviceTile(device: devices[i], onOpen: () => onOpen(devices[i])),
          childCount: devices.length,
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 16, 10),
      child: Row(
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class StatusDot extends StatelessWidget {
  final OnlineStatus status;
  const StatusDot(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = switch (status) {
      OnlineStatus.online => CupertinoColors.systemGreen,
      OnlineStatus.offline => CupertinoColors.systemGrey,
      OnlineStatus.unknown => CupertinoColors.systemGrey3,
    };
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
  }
}

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconBadge(this.icon, this.color, {super.key, this.size = 30});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: Icon(icon, color: CupertinoColors.white, size: size * 0.6),
    );
  }
}

Future<void> showMessage(
  BuildContext context,
  String title, [
  String? message,
]) {
  return showCupertinoDialog(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: message == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(message),
            ),
      actions: [
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// Exécute une action réseau et affiche l'erreur proprement si elle échoue.
Future<void> guard(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) await showMessage(context, 'Action impossible', '$e');
  }
}

/// Fond « grouped » d'iOS, page avec grand titre.
class LargeTitlePage extends StatelessWidget {
  final String title;
  final List<Widget> slivers;
  final Widget? trailing;
  final Widget? leading;
  final Future<void> Function()? onRefresh;
  final String? previousTitle;
  const LargeTitlePage({
    super.key,
    required this.title,
    required this.slivers,
    this.trailing,
    this.leading,
    this.onRefresh,
    this.previousTitle,
  });

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(title),
            trailing: trailing,
            leading: leading,
            previousPageTitle: previousTitle,
            border: null,
            backgroundColor: kBar,
          ),
          if (onRefresh != null)
            CupertinoSliverRefreshControl(onRefresh: onRefresh),
          ...slivers,
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}
