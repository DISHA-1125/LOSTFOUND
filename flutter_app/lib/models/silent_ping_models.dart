enum ItemStatus { safe, lost, foundPending }

enum EscrowState { none, locked, released, refunded }

class TrackedItem {
  TrackedItem({
    required this.id,
    required this.qrSlug,
    required this.name,
    required this.category,
    required this.status,
    required this.publicNote,
    required this.bountyLabel,
    this.escrowState = EscrowState.none,
    this.scanCount = 0,
  });

  final String id;
  String qrSlug;
  String name;
  String category;
  ItemStatus status;
  String publicNote;
  String bountyLabel;
  EscrowState escrowState;
  int scanCount;

  Map<String, dynamic> toJson() => {
        'id': id,
        'qrSlug': qrSlug,
        'name': name,
        'category': category,
        'status': status.name,
        'publicNote': publicNote,
        'bountyLabel': bountyLabel,
        'escrowState': escrowState.name,
        'scanCount': scanCount,
      };

  factory TrackedItem.fromJson(Map<String, dynamic> json) => TrackedItem(
        id: json['id'] as String,
        qrSlug: json['qrSlug'] as String,
        name: json['name'] as String,
        category: json['category'] as String,
        status: ItemStatus.values.byName(json['status'] as String),
        publicNote: json['publicNote'] as String,
        bountyLabel: json['bountyLabel'] as String,
        escrowState: EscrowState.values.byName(json['escrowState'] as String),
        scanCount: (json['scanCount'] as num?)?.toInt() ?? 0,
      );
}

class Landmark {
  const Landmark({
    required this.id,
    required this.name,
    required this.zone,
    required this.lat,
    required this.lng,
    this.isHub = false,
  });

  final String id;
  final String name;
  final String zone;
  final double lat;
  final double lng;
  final bool isHub;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'zone': zone,
        'lat': lat,
        'lng': lng,
        'isHub': isHub,
      };

  factory Landmark.fromJson(Map<String, dynamic> json) => Landmark(
        id: json['id'] as String,
        name: json['name'] as String,
        zone: json['zone'] as String,
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
        isHub: (json['isHub'] as bool?) ?? false,
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.pingId,
    required this.senderRole,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String pingId;
  final String senderRole;
  final String body;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'pingId': pingId,
        'senderRole': senderRole,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        pingId: json['pingId'] as String,
        senderRole: json['senderRole'] as String,
        body: json['body'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class PingRecord {
  PingRecord({
    required this.id,
    required this.itemId,
    required this.clientPingId,
    required this.otp,
    required this.createdAt,
    this.lat,
    this.lng,
    this.accuracyM,
    this.landmarkName,
    this.note = '',
    this.photoPath,
    this.isResolved = false,
    this.blocked = false,
    this.hubStatus = 'NONE',
  });

  final String id;
  final String itemId;
  final String clientPingId;
  final String otp;
  final DateTime createdAt;
  final double? lat;
  final double? lng;
  final int? accuracyM;
  final String? landmarkName;
  final String note;
  final String? photoPath;
  bool isResolved;
  bool blocked;
  String hubStatus;

  Map<String, dynamic> toJson() => {
        'id': id,
        'itemId': itemId,
        'clientPingId': clientPingId,
        'otp': otp,
        'createdAt': createdAt.toIso8601String(),
        'lat': lat,
        'lng': lng,
        'accuracyM': accuracyM,
        'landmarkName': landmarkName,
        'note': note,
        'photoPath': photoPath,
        'isResolved': isResolved,
        'blocked': blocked,
        'hubStatus': hubStatus,
      };

  factory PingRecord.fromJson(Map<String, dynamic> json) => PingRecord(
        id: json['id'] as String,
        itemId: json['itemId'] as String,
        clientPingId: json['clientPingId'] as String,
        otp: json['otp'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        accuracyM: (json['accuracyM'] as num?)?.toInt(),
        landmarkName: json['landmarkName'] as String?,
        note: (json['note'] as String?) ?? '',
        photoPath: json['photoPath'] as String?,
        isResolved: (json['isResolved'] as bool?) ?? false,
        blocked: (json['blocked'] as bool?) ?? false,
        hubStatus: (json['hubStatus'] as String?) ?? 'NONE',
      );
}

class QueuedPing {
  const QueuedPing({
    required this.clientPingId,
    required this.qrSlug,
    required this.itemName,
    required this.note,
    this.lat,
    this.lng,
    this.accuracyM,
    this.landmarkName,
    this.photoPath,
  });

  final String clientPingId;
  final String qrSlug;
  final String itemName;
  final String note;
  final double? lat;
  final double? lng;
  final int? accuracyM;
  final String? landmarkName;
  final String? photoPath;

  Map<String, dynamic> toJson() => {
        'clientPingId': clientPingId,
        'qrSlug': qrSlug,
        'itemName': itemName,
        'note': note,
        'lat': lat,
        'lng': lng,
        'accuracyM': accuracyM,
        'landmarkName': landmarkName,
        'photoPath': photoPath,
      };

  factory QueuedPing.fromJson(Map<String, dynamic> json) => QueuedPing(
        clientPingId: json['clientPingId'] as String,
        qrSlug: json['qrSlug'] as String,
        itemName: json['itemName'] as String,
        note: (json['note'] as String?) ?? '',
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        accuracyM: (json['accuracyM'] as num?)?.toInt(),
        landmarkName: json['landmarkName'] as String?,
        photoPath: json['photoPath'] as String?,
      );
}
