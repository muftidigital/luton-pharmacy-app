import 'dart:convert';

import 'package:flutter/foundation.dart';

enum AuthProviderType { guest, phone, google }

@immutable
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.provider,
    this.phone,
    this.email,
    this.token,
  });

  final String id;
  final String name;
  final AuthProviderType provider;
  final String? phone;
  final String? email;
  final String? token;

  bool get isGuest => provider == AuthProviderType.guest;
  bool get isSignedIn => !isGuest;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'LP';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static const AuthUser guest = AuthUser(
    id: 'guest',
    name: 'Guest Shopper',
    provider: AuthProviderType.guest,
  );

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'provider': provider.name,
      'phone': phone,
      'email': email,
      'token': token,
    };
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final providerName = json['provider'] as String? ?? 'guest';
    final provider = AuthProviderType.values.firstWhere(
      (value) => value.name == providerName,
      orElse: () => AuthProviderType.guest,
    );
    return AuthUser(
      id: json['id'] as String? ?? 'guest',
      name: json['name'] as String? ?? 'Luton Patient',
      provider: provider,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      token: json['token'] as String?,
    );
  }

  String toJsonString() => jsonEncode(toJson());

  factory AuthUser.fromJsonString(String raw) {
    return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}
