/// A lightweight catalogue entry shown in rows, grids and banners.
class TitleItem {
  final String identifier;
  final String title;
  final String? year;
  final String? description;

  const TitleItem({
    required this.identifier,
    required this.title,
    this.year,
    this.description,
  });

  /// Archive.org serves a generated poster/thumbnail for every item here.
  String get thumbnailUrl => 'https://archive.org/services/img/$identifier';

  factory TitleItem.fromJson(Map<String, dynamic> json) {
    return TitleItem(
      identifier: json['identifier'].toString(),
      title: _firstString(json['title']) ?? json['identifier'].toString(),
      year: _firstString(json['year']),
      description: _firstString(json['description']),
    );
  }
}

/// Archive.org fields can come back as a String or a List<String>.
String? _firstString(dynamic value) {
  if (value == null) return null;
  if (value is String) return value.trim().isEmpty ? null : value.trim();
  if (value is List && value.isNotEmpty) return value.first.toString().trim();
  return value.toString();
}
