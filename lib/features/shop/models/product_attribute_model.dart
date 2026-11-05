class ProductAttributeModel {
  String? name;
  final List<String>? values;

  ProductAttributeModel({this.name, this.values});

  /// Json Format
  Map<String, Object?> toJson() {
    return {'Name': name, 'Values': values};
  }

  static List<String> _toStringList(dynamic value) {
    if (value is! Iterable) return const [];
    return value.where((item) => item != null).map((item) => item.toString()).toList();
  }

  /// Map Json oriented document snapshot from Firebase to Model
  factory ProductAttributeModel.fromJson(Map<String, dynamic> document) {
    final data = document;

    if (data.isEmpty) return ProductAttributeModel();

    return ProductAttributeModel(
      name: (data['Name'] ?? data['name'] ?? '').toString(),
      values: _toStringList(data['Values'] ?? data['values']),
    );
  }
}
