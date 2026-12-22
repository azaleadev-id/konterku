import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../data/employee_repository.dart';

class EmployeeManagementPage extends StatefulWidget {
  const EmployeeManagementPage({super.key});

  @override
  State<EmployeeManagementPage> createState() => _EmployeeManagementPageState();
}

class _EmployeeManagementPageState extends State<EmployeeManagementPage> {
  final _repository = const EmployeeRepository();
  final _searchController = TextEditingController();
  List<EmployeeAccount> _employees = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadEmployees();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadEmployees() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final employees = await _repository.fetchEmployees();
      if (!mounted) return;
      setState(() {
        _employees = employees;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat karyawan: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _showEditor({EmployeeAccount? employee}) async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: employee?.name ?? '');
    final username = TextEditingController(text: employee?.username ?? '');
    final email = TextEditingController(text: employee?.email ?? '');
    final password = TextEditingController();
    final operatorPin = TextEditingController();
    var isActive = employee?.isActive ?? true;
    var isSaving = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(employee == null ? 'Tambah karyawan' : 'Edit karyawan'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Nama'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Nama wajib diisi.'
                          : null,
                    ),
                    TextFormField(
                      controller: username,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        helperText: '3–32 karakter: huruf kecil, angka, . _ -',
                      ),
                      validator: _validateUsername,
                    ),
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) =>
                          value == null ||
                              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(value.trim())
                          ? 'Masukkan email yang valid.'
                          : null,
                    ),
                    if (employee == null)
                      TextFormField(
                        controller: password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Kata sandi awal',
                          helperText: 'Minimal 8 karakter',
                        ),
                        validator: (value) => value == null || value.length < 8
                            ? 'Kata sandi minimal 8 karakter.'
                            : null,
                      ),
                    if (employee != null)
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Akun aktif'),
                        value: isActive,
                        onChanged: (value) =>
                            setDialogState(() => isActive = value),
                      ),
                    if (employee != null)
                      TextFormField(
                        controller: operatorPin,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'PIN Operator 6 digit',
                          helperText:
                              'Isi untuk membuat atau mengganti PIN operator.',
                        ),
                        validator: (value) {
                          final pin = value?.trim() ?? '';
                          if (pin.isNotEmpty &&
                              !RegExp(r'^\d{6}$').hasMatch(pin)) {
                            return 'PIN harus terdiri dari 6 digit.';
                          }
                          return null;
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() => isSaving = true);
                      try {
                        if (employee == null) {
                          await _repository.create(
                            name: name.text.trim(),
                            username: username.text.trim(),
                            email: email.text.trim(),
                            password: password.text,
                          );
                        } else {
                          await _repository.update(
                            employee,
                            name: name.text.trim(),
                            username: username.text.trim(),
                            email: email.text.trim(),
                            isActive: isActive,
                          );
                          if (operatorPin.text.trim().isNotEmpty) {
                            await _repository.setOperatorPin(
                              employee.id,
                              operatorPin.text.trim(),
                            );
                          }
                        }
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        setDialogState(() => isSaving = false);
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(content: Text(_errorMessage(error))),
                          );
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    username.dispose();
    email.dispose();
    password.dispose();
    operatorPin.dispose();
    if (saved == true && mounted) {
      await _loadEmployees();
      _showMessage(
        employee == null
            ? 'Akun karyawan berhasil dibuat.'
            : 'Data karyawan diperbarui.',
      );
    }
  }

  String? _validateUsername(String? value) {
    final normalized = value?.trim() ?? '';
    return RegExp(r'^[a-zA-Z0-9._-]{3,32}$').hasMatch(normalized)
        ? null
        : 'Username harus 3–32 karakter dan memakai huruf, angka, . _ atau -.';
  }

  Future<void> _resetPassword(EmployeeAccount employee) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset kata sandi'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kata sandi baru untuk ${employee.username}.'),
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Kata sandi baru'),
                validator: (value) => value == null || value.length < 8
                    ? 'Minimal 8 karakter.'
                    : null,
              ),
              const SizedBox(height: 8),
              const Text('Sesi karyawan akan dikeluarkan setelah reset.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    final newPassword = controller.text;
    controller.dispose();
    if (confirmed != true) return;
    try {
      await _repository.resetPassword(employee.id, newPassword);
      if (mounted) _showMessage('Kata sandi karyawan berhasil direset.');
    } catch (error) {
      if (mounted) _showMessage(_errorMessage(error), isError: true);
    }
  }

  Future<void> _toggleStatus(EmployeeAccount employee) async {
    final nextActive = !employee.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          nextActive ? 'Aktifkan karyawan?' : 'Nonaktifkan karyawan?',
        ),
        content: Text(
          nextActive
              ? 'Akun ${employee.name} dapat masuk kembali.'
              : 'Akun ${employee.name} tidak dapat masuk sampai diaktifkan kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(nextActive ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.update(
        employee,
        name: employee.name,
        username: employee.username,
        email: employee.email,
        isActive: nextActive,
      );
      await _loadEmployees();
      if (mounted) {
        _showMessage(
          nextActive ? 'Karyawan diaktifkan.' : 'Karyawan dinonaktifkan.',
        );
      }
    } catch (error) {
      if (mounted) _showMessage(_errorMessage(error), isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  String _errorMessage(Object error) =>
      error is ApiException ? error.message : 'Terjadi kesalahan: $error';

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final employees = _employees.where((employee) {
      return query.isEmpty ||
          employee.name.toLowerCase().contains(query) ||
          employee.username.toLowerCase().contains(query) ||
          employee.email.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Manajemen Karyawan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEditor(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Tambah karyawan'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: RefreshIndicator(
              onRefresh: _loadEmployees,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  Text(
                    'Atur akses akun karyawan toko ini.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Cari nama, username, atau email',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_isLoading && _employees.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null && _employees.isEmpty)
                    _EmployeeError(message: _error!, onRetry: _loadEmployees)
                  else if (employees.isEmpty)
                    _EmployeeEmpty(hasSearch: query.isNotEmpty)
                  else
                    ...employees.map(_employeeCard),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _employeeCard(EmployeeAccount employee) {
    final color = employee.isActive ? const Color(0xFF15803D) : Colors.grey;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFDBEAFE),
          foregroundColor: const Color(0xFF1D4ED8),
          child: Text(
            employee.name.trim().isEmpty
                ? '?'
                : employee.name.trim()[0].toUpperCase(),
          ),
        ),
        title: Text(
          employee.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('@${employee.username}\n${employee.email}'),
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text(employee.isActive ? 'Aktif' : 'Nonaktif'),
              labelStyle: TextStyle(color: color, fontWeight: FontWeight.w700),
              side: BorderSide(color: color.withValues(alpha: 0.24)),
              backgroundColor: color.withValues(alpha: 0.08),
            ),
            PopupMenuButton<String>(
              onSelected: (action) {
                if (action == 'edit') _showEditor(employee: employee);
                if (action == 'password') _resetPassword(employee);
                if (action == 'status') _toggleStatus(employee);
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit akun')),
                const PopupMenuItem(
                  value: 'password',
                  child: Text('Reset kata sandi'),
                ),
                PopupMenuItem(
                  value: 'status',
                  child: Text(employee.isActive ? 'Nonaktifkan' : 'Aktifkan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmployeeError extends StatelessWidget {
  const _EmployeeError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

class _EmployeeEmpty extends StatelessWidget {
  const _EmployeeEmpty({required this.hasSearch});

  final bool hasSearch;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 52),
    child: Column(
      children: [
        const Icon(Icons.groups_outlined, size: 42),
        const SizedBox(height: 12),
        Text(hasSearch ? 'Karyawan tidak ditemukan.' : 'Belum ada karyawan.'),
        if (!hasSearch) ...[
          const SizedBox(height: 4),
          const Text('Tambahkan akun karyawan untuk toko ini.'),
        ],
      ],
    ),
  );
}
