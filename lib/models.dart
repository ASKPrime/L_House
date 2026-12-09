enum DeviceKind { computer, tv, light }

extension DeviceKindLabel on DeviceKind {
  String get label => switch (this) {
    DeviceKind.computer => 'Ordinateur',
    DeviceKind.tv => 'Télévision',
    DeviceKind.light => 'Éclairage',
  };
}

enum OnlineStatus { unknown, online, offline }

class Room {
  final String id;
  String name;
  String icon; // clé dans roomIcons (ui/icons.dart)

  Room({required this.id, required this.name, this.icon = 'bed'});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'icon': icon};
  factory Room.fromJson(Map<String, dynamic> j) =>
      Room(id: j['id'], name: j['name'], icon: j['icon'] ?? 'bed');
}

class Device {
  final String id;
  String name;
  DeviceKind kind;
  String roomId;
  String ip;
  String mac; // ordinateurs : pour le Wake-on-LAN
  String model; // texte libre (« TCL 55" P8K », « Govee H6199 »…)
  bool favorite;
  bool paired; // TV : appairage Android TV Remote fait
  String agentToken; // ordinateur : code de l'agent Maison
  String pcId; // TV : ordinateur branché en HDMI
  String pcDisplayId; // TV : identifiant de cet écran côté PC
  int pcHdmiInput; // TV : entrée HDMI du PC (0 = inconnue)
  int consoleHdmiInput; // TV : entrée HDMI de la console (0 = inconnue)

  Device({
    required this.id,
    required this.name,
    required this.kind,
    required this.roomId,
    this.ip = '',
    this.mac = '',
    this.model = '',
    this.favorite = false,
    this.paired = false,
    this.agentToken = '',
    this.pcId = '',
    this.pcDisplayId = '',
    this.pcHdmiInput = 0,
    this.consoleHdmiInput = 0,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'roomId': roomId,
    'ip': ip,
    'mac': mac,
    'model': model,
    'favorite': favorite,
    'paired': paired,
    'agentToken': agentToken,
    'pcId': pcId,
    'pcDisplayId': pcDisplayId,
    'pcHdmiInput': pcHdmiInput,
    'consoleHdmiInput': consoleHdmiInput,
  };

  factory Device.fromJson(Map<String, dynamic> j) => Device(
    id: j['id'],
    name: j['name'],
    kind: DeviceKind.values.byName(j['kind']),
    roomId: j['roomId'],
    ip: j['ip'] ?? '',
    mac: (j['mac'] as String? ?? '').isEmpty && j['id'] == 'tv-tcl'
        ? '28:7B:11:90:E9:5C' // TV d'Alexis (Wi-Fi)
        : j['mac'] ?? '',
    model: j['model'] ?? '',
    favorite: j['favorite'] ?? false,
    paired: j['paired'] ?? false,
    agentToken: j['agentToken'] ?? '',
    // Anciennes sauvegardes : la TV d'Alexis est branchée au PC fixe.
    pcId: j['pcId'] ?? (j['id'] == 'tv-tcl' ? 'pc-fixe' : ''),
    pcDisplayId: j['pcDisplayId'] ?? '',
    pcHdmiInput: j['pcHdmiInput'] ?? 0,
    consoleHdmiInput: j['consoleHdmiInput'] ?? 0,
  );
}

/// Compte d'un membre de la famille : ses appareils principaux s'affichent
/// dans la barre du bas.
class Profile {
  final String id;
  String name;
  int color; // ARGB
  List<String> tabs; // identifiants d'appareils, 4 au maximum

  Profile({
    required this.id,
    required this.name,
    required this.color,
    List<String>? tabs,
  }) : tabs = tabs ?? [];

  String get initial =>
      name.isEmpty ? '?' : name.characters.first.toUpperCase();

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': color,
    'tabs': tabs,
  };
  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    id: j['id'],
    name: j['name'],
    color: j['color'],
    tabs: List<String>.from(j['tabs'] ?? []),
  );
}

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}

List<Profile> defaultProfiles() => [
  Profile(
    id: 'alexis',
    name: 'Alexis',
    color: 0xFF0A84FF,
    tabs: ['pc-fixe', 'macbook', 'tv-tcl'],
  ),
  Profile(
    id: 'melanie',
    name: 'Melanie',
    color: 0xFFFF375F,
    tabs: ['tv-chambre-2', 'tv-salon'],
  ),
  Profile(
    id: 'solenne',
    name: 'Solenne',
    color: 0xFFBF5AF2,
    tabs: ['tv-chambre-2', 'tv-salon'],
  ),
  Profile(id: 'maman', name: 'Maman', color: 0xFF30D158, tabs: ['tv-salon']),
  Profile(id: 'vivien', name: 'Vivien', color: 0xFFFF9F0A, tabs: ['tv-salon']),
];

/// Maison de départ, d'après l'inventaire du réseau (modifiable dans Réglages).
(List<Room>, List<Device>) defaultHome() {
  final rooms = [
    Room(id: 'chambre-alexis', name: 'Chambre d\'Alexis', icon: 'bed'),
    Room(id: 'chambre-2', name: 'Chambre 2', icon: 'bed'),
    Room(id: 'salon', name: 'Salon', icon: 'sofa'),
  ];
  final devices = [
    Device(
      id: 'pc-fixe',
      name: 'PC fixe',
      kind: DeviceKind.computer,
      roomId: 'chambre-alexis',
      model: 'Windows · DESKTOP-V92UFUO',
    ),
    Device(
      id: 'macbook',
      name: 'MacBook',
      kind: DeviceKind.computer,
      roomId: 'chambre-alexis',
      model: 'macOS · MBP-de-Alexis',
    ),
    Device(
      id: 'tv-tcl',
      name: 'TV',
      kind: DeviceKind.tv,
      roomId: 'chambre-alexis',
      ip: '192.168.1.170',
      mac: '28:7B:11:90:E9:5C',
      model: 'TCL 55" P8K · Google TV',
      pcId: 'pc-fixe',
    ),
    Device(
      id: 'led-govee',
      name: 'LED de la TV',
      kind: DeviceKind.light,
      roomId: 'chambre-alexis',
      ip: '192.168.1.72',
      model: 'Govee',
    ),
    Device(
      id: 'tv-chambre-2',
      name: 'TV chambre 2',
      kind: DeviceKind.tv,
      roomId: 'chambre-2',
      model: 'Boîtier Android TV Earda',
    ),
    Device(
      id: 'tv-salon',
      name: 'TV du salon',
      kind: DeviceKind.tv,
      roomId: 'salon',
      ip: '192.168.1.62',
      model: 'Décodeur Bbox TV (Android TV)',
    ),
  ];
  return (rooms, devices);
}
