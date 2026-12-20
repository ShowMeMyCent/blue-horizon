import 'package:equatable/equatable.dart';

enum UserRole {
  administrator,
  operator,
  viewer;

  static UserRole parse(String? raw) => UserRole.values.firstWhere(
        (r) => r.name == raw?.toLowerCase(),
        orElse: () => UserRole.viewer,
      );

  String get label => switch (this) {
        administrator => 'Administrator',
        operator => 'Ground Station Operator',
        viewer => 'Viewer',
      };
}

class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.organization,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        role: UserRole.parse(json['role'] as String?),
        organization: json['organization'] as String?,
      );

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? organization;

  /// Only operators and administrators may acknowledge or resolve SOS events.
  bool get canHandleEmergencies => role != UserRole.viewer;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role.name,
        'organization': organization,
      };

  @override
  List<Object?> get props => [id, name, email, role, organization];
}
