class CategoryModel {
  final String id;
  final String nameAr;
  final String slug;
  final String? iconUrl;
  final DateTime createdAt;

  const CategoryModel({
    required this.id,
    required this.nameAr,
    required this.slug,
    this.iconUrl,
    required this.createdAt,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'] as String,
      nameAr: (json['name_ar'] ?? '') as String,
      slug: (json['slug'] ?? '') as String,
      iconUrl: json['icon_url'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name_ar': nameAr,
      'slug': slug,
      'icon_url': iconUrl,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
