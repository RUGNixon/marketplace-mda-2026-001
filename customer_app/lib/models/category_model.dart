class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
    this.parentId,
    this.imageUrl,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String slug;
  final String? description;
  final String? parentId;
  final String? imageUrl;
  final int sortOrder;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      description: json['description']?.toString(),
      parentId: json['parent_id']?.toString(),
      imageUrl: json['image_url']?.toString(),
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}

