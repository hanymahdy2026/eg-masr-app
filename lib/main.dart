enum ChatContactSource { friend, phoneContact }

enum ChatMessageKind { text, image, file, video, location, voiceNote }

class PersonalAppPermissions {
  final bool photosAccess;
  final bool contactsAccess;
  final bool linksAccess;
  final bool locationAccess;

  const PersonalAppPermissions({
    this.photosAccess = false,
    this.contactsAccess = false,
    this.linksAccess = true,
    this.locationAccess = false,
  });
}

class ChatThreadModel {
  final String id;
  final String title;
  final bool isGroup;
  final ChatContactSource sourceType;
  final List<String> memberIds;
  final String? lastMessagePreview;
  final DateTime? lastMessageAt;

  const ChatThreadModel({
    required this.id,
    required this.title,
    required this.isGroup,
    required this.sourceType,
    required this.memberIds,
    this.lastMessagePreview,
    this.lastMessageAt,
  });
}

class ChatMessageModel {
  final String id;
  final String threadId;
  final String senderId;
  final ChatMessageKind kind;
  final String? textOrCaption;
  final String? mediaUrlOrPath;
  final String? fileName;
  final Duration? videoDuration; // الحد الأقصى المسموح: 3 ساعات
  final Duration? voiceDuration;
  final double? latitude;
  final double? longitude;
  final bool isForwarded;
  final String? forwardedFromLabel;
  final DateTime createdAt;

  const ChatMessageModel({
    required this.id,
    required this.threadId,
    required this.senderId,
    required this.kind,
    this.textOrCaption,
    this.mediaUrlOrPath,
    this.fileName,
    this.videoDuration,
    this.voiceDuration,
    this.latitude,
    this.longitude,
    this.isForwarded = false,
    this.forwardedFromLabel,
    required this.createdAt,
  });

  static const Duration maxAllowedVideoDuration = Duration(hours: 3);

  static bool isVideoDurationAllowed(Duration duration) {
    return duration > Duration.zero && duration <= maxAllowedVideoDuration;
  }
}
