class AdBannerModel {
  final String id;
  final String title;
  final String mediaType; // 'image' | 'video'
  final String mediaUrl;
  final String? linkUrl;
  final int durationSeconds;
  final int sortOrder;
  final bool isActive;
  final DateTime createdAt;

  const AdBannerModel({
    required this.id,
    this.title = '',
    this.mediaType = 'image',
    required this.mediaUrl,
    this.linkUrl,
    this.durationSeconds = 10,
    this.sortOrder = 0,
    this.isActive = true,
    required this.createdAt,
  });

  bool get isVideo => mediaType == 'video';

  factory AdBannerModel.fromJson(Map<String, dynamic> json) {
    final rawDuration = ((json['duration_seconds'] ?? 10) as num).toInt();
    return AdBannerModel(
      id: json['id'].toString(),
      title: (json['title'] ?? '') as String,
      mediaType: (json['media_type'] == 'video') ? 'video' : 'image',
      mediaUrl: (json['media_url'] ?? '') as String,
      linkUrl: json['link_url'] as String?,
      durationSeconds: rawDuration < 3 ? 10 : rawDuration,
      sortOrder: ((json['sort_order'] ?? 0) as num).toInt(),
      isActive: (json['is_active'] ?? true) as bool,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  AdBannerModel copyWith({
    String? title,
    String? mediaType,
    String? mediaUrl,
    String? linkUrl,
    int? durationSeconds,
    int? sortOrder,
    bool? isActive,
  }) {
    return AdBannerModel(
      id: id,
      title: title ?? this.title,
      mediaType: mediaType ?? this.mediaType,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      linkUrl: linkUrl ?? this.linkUrl,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }
}
