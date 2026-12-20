import 'machine_category.dart';

/// 機種モデル(店舗に紐づく、Firebase非依存)
class Machine {
  final String id;
  final String storeId;
  final String name;
  final MachineCategory category;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Machine({
    required this.id,
    required this.storeId,
    required this.name,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
  });

  Machine copyWith({
    String? id,
    String? storeId,
    String? name,
    MachineCategory? category,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Machine(
      id: id ?? this.id,
      storeId: storeId ?? this.storeId,
      name: name ?? this.name,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'category': category.name,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  /// 端末内保存用のJSON表現
  Map<String, dynamic> toJson() => {
        'id': id,
        'storeId': storeId,
        'name': name,
        'category': category.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Machine.fromJson(Map<String, dynamic> json) => Machine(
        id: json['id'] as String,
        storeId: json['storeId'] as String,
        name: json['name'] as String,
        category: MachineCategory.fromName(json['category'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}
