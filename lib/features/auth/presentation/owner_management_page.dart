import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../data/owner_repository.dart';

class OwnerManagementPage extends StatefulWidget {
  const OwnerManagementPage({super.key, required this.onLogout});

  final Future<void> Function() onLogout;

  @override
  State<OwnerManagementPage> createState() => _OwnerManagementPageState();
}

class _OwnerManagementPageState extends State<OwnerManagementPage> {
  final _repository = const OwnerRepository();
  final _searchController = TextEditingController();
  List<OwnerAccount> _owners = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadOwners();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOwners() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final owners = await _repository.fetchOwners();
      if (!mounted) return;
      setState(() {
        _owners = owners;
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
        _error = 'Gagal memuat akun owner: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _editOwner({OwnerAccount? owner}) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: owner?.name ?? '');
    final usernameController = TextEditingController(
      text: owner?.username ?? '',
    );
    final emailController = TextEditingController(text: owner?.email ?? '');
    final passwordController = TextEditingController();
    var isActive = owner?.isActive ?? true;
    var isSaving = false;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(owner == null ? 'Tambah owner' : 'Edit owner'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Nama'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Nama wajib diisi.'
                          : null,
                    ),
                    TextFormField(
                      controller: usernameController,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        helperText: '3–32 karakter: huruf kecil, angka, . _ -',
                      ),
                      validator: (value) => _validateUsername(value),
                    ),
                    TextFormField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) =>
                          value == null ||
                              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(value.trim())
                          ? 'Masukkan email yang valid.'
                          : null,
                    ),
                    if (owner == null)
                      TextFormField(
                        controller: passwordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Kata sandi awal',
                          helperText: 'Minimal 8 karakter',
                        ),
                        validator: (value) => value == null || value.length < 8
                            ? 'Kata sandi minimal 8 karakter.'
                            : null,
                      ),
                    if (owner != null)
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Akun aktif'),
                        value: isActive,
                        onChanged: (value) =>
                            setDialogState(() => isActive = value),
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
                        if (owner == null) {
                          await _repository.createOwner(
                            name: nameController.text.trim(),
                            username: usernameController.text.trim(),
                            email: emailController.text.trim(),
                            password: passwordController.text,
                          );
                        } else {
                          await _repository.updateOwner(
                            owner,
                            name: nameController.text.trim(),
                            username: usernameController.text.trim(),
                            email: emailController.text.trim(),
                            isActive: isActive,
                          );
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
    nameController.dispose();
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    if (result == true && mounted) {
      await _loadOwners();
      _showMessage(
        owner == null
            ? 'Owner berhasil ditambahkan.'
            : 'Data owner diperbarui.',
      );
    }
  }

  String? _validateUsername(String? value) {
    final username = value?.trim() ?? '';
    return RegExp(r'^[a-zA-Z0-9._-]{3,32}$').hasMatch(username)
        ? null
        : 'Username harus 3–32 karakter dan memakai huruf, angka, . _ atau -.';
  }

  Future<void> _resetPassword(OwnerAccount owner) async {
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
              Text('Kata sandi baru untuk ${owner.username}.'),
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
              const Text('Sesi owner yang sedang aktif akan dikeluarkan.'),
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
    final password = controller.text;
    controller.dispose();
    if (confirmed != true) return;
    try {
      await _repository.resetPassword(owner.id, password);
      if (mounted) _showMessage('Kata sandi berhasil direset.');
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
    final visibleOwners = _owners.where((owner) {
      return query.isEmpty ||
          owner.name.toLowerCase().contains(query) ||
          owner.username.toLowerCase().contains(query) ||
          owner.email.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengelolaan Owner'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editOwner(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Tambah owner'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: RefreshIndicator(
              onRefresh: _loadOwners,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  Text(
                    'Kelola akun toko dan akses owner.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Cari nama, username, atau email',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close),
                            ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_isLoading && _owners.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null && _owners.isEmpty)
                    _ErrorPanel(message: _error!, onRetry: _loadOwners)
                  else if (visibleOwners.isEmpty)
                    _EmptyOwners(hasSearch: query.isNotEmpty)
                  else
                    ...visibleOwners.map(_ownerCard),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ownerCard(OwnerAccount owner) {
    final color = owner.isActive ? const Color(0xFF15803D) : Colors.grey;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFDBEAFE),
          foregroundColor: const Color(0xFF1D4ED8),
          child: Text(
            owner.name.trim().isEmpty
                ? '?'
                : owner.name.trim()[0].toUpperCase(),
          ),
        ),
        title: Text(
          owner.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('@${owner.username}\n${owner.email}'),
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text(owner.isActive ? 'Aktif' : 'Nonaktif'),
              labelStyle: TextStyle(color: color, fontWeight: FontWeight.w700),
              side: BorderSide(color: color.withValues(alpha: 0.24)),
              backgroundColor: color.withValues(alpha: 0.08),
            ),
            PopupMenuButton<String>(
              onSelected: (action) {
                if (action == 'edit') _editOwner(owner: owner);
                if (action == 'password') _resetPassword(owner);
                if (action == 'status') _toggleOwner(owner);
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit akun')),
                const PopupMenuItem(
                  value: 'password',
                  child: Text('Reset kata sandi'),
                ),
                PopupMenuItem(
                  value: 'status',
                  child: Text(
                    owner.isActive ? 'Nonaktifkan owner' : 'Aktifkan owner',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleOwner(OwnerAccount owner) async {
    final nextActive = !owner.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(nextActive ? 'Aktifkan owner?' : 'Nonaktifkan owner?'),
        content: Text(
          nextActive
              ? 'Owner ${owner.name} dapat masuk kembali.'
              : 'Owner ${owner.name} dan karyawannya akan kehilangan akses masuk.',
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
      await _repository.updateOwner(
        owner,
        name: owner.name,
        username: owner.username,
        email: owner.email,
        isActive: nextActive,
      );
      await _loadOwners();
      if (mounted) {
        _showMessage(nextActive ? 'Owner diaktifkan.' : 'Owner dinonaktifkan.');
      }
    } catch (error) {
      if (mounted) _showMessage(_errorMessage(error), isError: true);
    }
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 42),
          const SizedBox(height: 12),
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

class _EmptyOwners extends StatelessWidget {
  const _EmptyOwners({required this.hasSearch});

  final bool hasSearch;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 52),
    child: Column(
      children: [
        Icon(
          hasSearch ? Icons.search_off : Icons.storefront_outlined,
          size: 42,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 12),
        Text(hasSearch ? 'Owner tidak ditemukan.' : 'Belum ada akun owner.'),
        if (!hasSearch) ...[
          const SizedBox(height: 4),
          const Text('Tambahkan owner untuk mulai mengelola toko.'),
        ],
      ],
    ),
  );
}
