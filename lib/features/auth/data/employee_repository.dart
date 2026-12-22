import '../../../core/network/api_client.dart';

class EmployeeAccount {
  const EmployeeAccount({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
    required this.isActive,
  });

  final String id;
  final String name;
  final String username;
  final String email;
  final bool isActive;

  factory EmployeeAccount.fromJson(Map<String, dynamic> json) {
    final active = json['is_active'];
    return EmployeeAccount(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      isActive: active == true || active == 1 || active == '1',
    );
  }
}

class EmployeeRepository {
  const EmployeeRepository();

  Future<List<EmployeeAccount>> fetchEmployees() async {
    final response = await ApiClient.getJson('/api/employees');
    final data = response['data'];
    final employees = data is Map<String, dynamic> ? data['employees'] : null;
    if (employees is! List) {
      throw const ApiException('Respons daftar karyawan tidak valid.');
    }
    return employees
        .whereType<Map<String, dynamic>>()
        .map(EmployeeAccount.fromJson)
        .toList();
  }

  Future<void> create({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    await ApiClient.postJson(
      '/api/employees',
      data: {
        'name': name,
        'username': username,
        'email': email,
        'password': password,
      },
    );
  }

  Future<void> update(
    EmployeeAccount employee, {
    required String name,
    required String username,
    required String email,
    required bool isActive,
  }) async {
    await ApiClient.putJson(
      '/api/employees/${employee.id}',
      data: {
        'name': name,
        'username': username,
        'email': email,
        'is_active': isActive,
      },
    );
  }

  Future<void> resetPassword(String employeeId, String newPassword) async {
    await ApiClient.postJson(
      '/api/employees/$employeeId/password/reset',
      data: {'new_password': newPassword},
    );
  }

  Future<void> setOperatorPin(String employeeId, String pin) async {
    await ApiClient.postJson(
      '/api/employees/$employeeId/operator-pin',
      data: {'pin': pin},
    );
  }
}
