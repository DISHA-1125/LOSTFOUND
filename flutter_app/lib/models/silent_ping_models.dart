enum ItemStatus { safe, lost, foundPending }

enum ProfileAvatar {
  person, paw, eye, flower, moon, star, anika, miles, yuna, ravi, iris, eli;

  static ProfileAvatar? parse(Object? name) =>
      values.where((avatar) => avatar.name == name).firstOrNull;
}

enum EscrowState { none, locked, released, refunded }

class TrackedItem {
  TrackedItem({
    required this.id,
    required this.qrSlug,
    required this.name,
    required this.category,
    required this.status,
    required this.publicNote,
    this.lastSeenPlace = '',
    required this.bountyLabel,
    this.escrowState = EscrowState.none,
    this.scanCount = 0,
    this.handedOver = false,
    this.reportClaimed = false,
    this.sharedInFeed = false,
  });

  final String id;
  String qrSlug;
  String name;
  String category;
  ItemStatus status;
  String publicNote;
  String lastSeenPlace;
  String bountyLabel;
  EscrowState escrowState;
  int scanCount;
  bool handedOver;
  final bool reportClaimed;
  final bool sharedInFeed;

  Map<String, dynamic> toJson() => {
        'id': id,
        'qrSlug': qrSlug,
        'name': name,
        'category': category,
        'status': status.name,
        'publicNote': publicNote,
        'lastSeenPlace': lastSeenPlace,
        'bountyLabel': bountyLabel,
        'escrowState': escrowState.name,
        'scanCount': scanCount,
        'handedOver': handedOver,
      };

  factory TrackedItem.fromJson(Map<String, dynamic> json) => TrackedItem(
        id: json['id'] as String,
        qrSlug: json['qrSlug'] as String,
        name: json['name'] as String,
        category: json['category'] as String,
        status: ItemStatus.values.byName(json['status'] as String),
        publicNote: json['publicNote'] as String,
        lastSeenPlace: (json['lastSeenPlace'] as String?) ?? '',
        bountyLabel: json['bountyLabel'] as String,
        escrowState: EscrowState.values.byName((json['escrowState'] as String?) ?? 'none'),
        scanCount: (json['scanCount'] as num?)?.toInt() ?? 0,
        handedOver: json['handedOver'] == true,
        reportClaimed: json['reportClaimed'] == true,
        sharedInFeed: json['publishedAt'] is num,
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

class LiveLocation {
  const LiveLocation(
      {required this.latitude,
      required this.longitude,
      required this.accuracy,
      required this.capturedAt,
      required this.expiresAt});

  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime capturedAt;
  final DateTime expiresAt;

  factory LiveLocation.fromJson(Map<String, dynamic> json) => LiveLocation(
        latitude: (json['lat'] as num).toDouble(),
        longitude: (json['lng'] as num).toDouble(),
        accuracy: (json['accuracy'] as num).toDouble(),
        capturedAt:
            DateTime.fromMillisecondsSinceEpoch(json['capturedAt'] as int),
        expiresAt:
            DateTime.fromMillisecondsSinceEpoch(json['expiresAt'] as int),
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
    this.pickupLandmark,
    this.ownerName,
    this.finderName,
    this.ownerAvatar,
    this.finderAvatar,
    this.note = '',
    this.photoPath,
    this.hasProofPhoto = false,
    this.isResolved = false,
    this.blocked = false,
    this.hubStatus = 'NONE',
    this.liveLocation,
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
  final String? pickupLandmark;
  final String? ownerName;
  final String? finderName;
  final ProfileAvatar? ownerAvatar;
  final ProfileAvatar? finderAvatar;
  final String note;
  final String? photoPath;
  final bool hasProofPhoto;
  bool isResolved;
  bool get handoffCompleted => isResolved && hubStatus != 'ABANDONED';
  bool blocked;
  String hubStatus;
  final LiveLocation? liveLocation;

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
        pickupLandmark: json['pickupLandmark'] as String?,
        ownerName: json['ownerName'] as String?,
        finderName: json['finderName'] as String?,
        ownerAvatar: ProfileAvatar.parse(json['ownerAvatar']),
        finderAvatar: ProfileAvatar.parse(json['finderAvatar']),
        note: (json['note'] as String?) ?? '',
        photoPath: json['photoPath'] as String?,
        hasProofPhoto: json['hasProofPhoto'] == true,
        isResolved: (json['isResolved'] as bool?) ?? false,
        blocked: (json['blocked'] as bool?) ?? false,
        hubStatus: (json['hubStatus'] as String?) ?? 'NONE',
        liveLocation: json['liveLocation'] is Map<String, dynamic>
            ? LiveLocation.fromJson(
                json['liveLocation'] as Map<String, dynamic>)
            : null,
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
