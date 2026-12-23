import 'user_role.dart';

/// Пользователь (backend `UserResponse`): id, name, email, phone, role,
/// tenantId/tenantSlug, hasPassword, avatarUrl (хеш пароля не отдаётся).
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.hasPassword,
    this.phone,
    this.tenantId,
    this.tenantSlug,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String email;
  final String? phone;
  final UserRole role;
  final String? tenantId;

  /// Слаг точки пользователя (backend резолвит по tenantId).
  final String? tenantSlug;
  final bool hasPassword;
  final String? avatarUrl;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      role: UserRole.fromApi(json['role'] as String?),
      tenantId: json['tenantId'] as String?,
      tenantSlug: json['tenantSlug'] as String?,
      hasPassword: json['hasPassword'] as bool? ?? false,
      avatarUrl: json['avatarUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'role': role.apiValue,
        'tenantId': tenantId,
        'tenantSlug': tenantSlug,
        'hasPassword': hasPassword,
        'avatarUrl': avatarUrl,
      };
}
