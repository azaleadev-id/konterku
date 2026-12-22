import '../../../core/network/api_client.dart';

class OwnerAccount {
  const OwnerAccount({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
    required this.isActive,
    this.lastLoginAt,
  });

  final String id;
  final String name;
  final String username;
  final String email;
  final bool isActive;
  final String? lastLoginAt;

  factory OwnerAccount.fromJson(Map<String, dynamic> json) {
    final active = json['is_active'];
    return OwnerAccount(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      isActive: active == true || active == 1 || active == '1',
      lastLoginAt: json['last_login_at']?.toString(),
    );
  }
}

class OwnerRepository {
  const OwnerRepository();

  Future<List<OwnerAccount>> fetchOwners() async {
    final response = await ApiClient.getJson('/api/owners');
    final data = response['data'];
    final owners = data is Map<String, dynamic> ? data['owners'] : null;
    if (owners is! List) {
      throw const ApiException('Respons daftar owner tidak valid.');
    }
    return owners
        .whereType<Map<String, dynamic>>()
        .map(OwnerAccount.fromJson)
        .toList();
  }

  Future<void> createOwner({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    await ApiClient.postJson(
      '/api/owners',
      data: {
        'name': name,
        'username': username,
        'email': email,
        'password': password,
      },
    );
  }

  Future<void> updateOwner(
    OwnerAccount owner, {
    required String name,
    required String username,
    required String email,
    required bool isActive,
  }) async {
    await ApiClient.putJson(
      '/api/owners/${owner.id}',
      data: {
        'name': name,
        'username': username,
        'email': email,
        'is_active': isActive,
      },
    );
  }

  Future<void> resetPassword(String ownerId, String newPassword) async {
    await ApiClient.postJson(
      '/api/owners/$ownerId/password/reset',
      data: {'new_password': newPassword},
    );
  }
}
