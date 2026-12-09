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
  };

  factory Device.fromJson(Map<String, dynamic> j) => Device(
    id: j['id'],
    name: j['name'],
    kind: DeviceKind.values.byName(j['kind']),
    roomId: j['roomId'],
    ip: j['ip'] ?? '',
    mac: j['mac'] ?? '',
    model: j['model'] ?? '',
    favorite: j['favorite'] ?? false,
    paired: j['paired'] ?? false,
  );
}

/// Maison de départ, d'après l'inventaire du réseau (modifiable dans Réglages).
(List<Room>, List<Device>) defaultHome() {
  final rooms = [
    Room(id: 'chambre-alex', name: 'Ma chambre', icon: 'bed'),
    Room(id: 'chambre-soeur', name: 'Chambre de ma sœur', icon: 'bed'),
    Room(id: 'salon', name: 'Salon', icon: 'sofa'),
  ];
  final devices = [
    Device(
      id: 'tv-tcl',
      name: 'TV TCL',
      kind: DeviceKind.tv,
      roomId: 'chambre-alex',
      ip: '192.168.1.170',
      model: 'TCL 55" P8K · Google TV',
      favorite: true,
    ),
    Device(
      id: 'led-govee',
      name: 'LED de la TV',
      kind: DeviceKind.light,
      roomId: 'chambre-alex',
      ip: '192.168.1.72',
      model: 'Govee',
      favorite: true,
    ),
    Device(
      id: 'pc-fixe',
      name: 'PC fixe',
      kind: DeviceKind.computer,
      roomId: 'chambre-alex',
      model: 'Windows · DESKTOP-V92UFUO',
      favorite: true,
    ),
    Device(
      id: 'macbook',
      name: 'MacBook Pro',
      kind: DeviceKind.computer,
      roomId: 'chambre-alex',
      model: 'macOS · MBP-de-Alexis',
    ),
    Device(
      id: 'tv-soeur',
      name: 'TV de ma sœur',
      kind: DeviceKind.tv,
      roomId: 'chambre-soeur',
      model: 'Boîtier Android TV Earda',
    ),
    Device(
      id: 'tv-salon',
      name: 'TV du salon',
      kind: DeviceKind.tv,
      roomId: 'salon',
      ip: '192.168.1.62',
      model: 'Décodeur Bbox TV (Android TV)',
      favorite: true,
    ),
  ];
  return (rooms, devices);
}
