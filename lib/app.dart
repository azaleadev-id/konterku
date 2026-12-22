import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/login_page.dart';
import 'features/auth/presentation/owner_management_page.dart';
import 'features/dashboard/presentation/dashboard_page.dart';

class QQJayaCellApp extends StatelessWidget {
  const QQJayaCellApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Konterku',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  final _repository = AuthRepository();
  AuthUser? _user;
  Object? _restoreError;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    setState(() {
      _checking = true;
      _restoreError = null;
    });
    try {
      final user = await _repository.restoreSession();
      if (mounted) setState(() => _user = user);
    } catch (error) {
      if (mounted) setState(() => _restoreError = error);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _onLoggedIn(AuthUser user) => setState(() => _user = user);

  Future<void> _logout() async {
    await _repository.logout();
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_restoreError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Sesi belum dapat diperiksa. Periksa koneksi API.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _restore,
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final user = _user;
    if (user == null) return LoginPage(onLoggedIn: _onLoggedIn);
    if (user.role == 'superadmin') {
      return OwnerManagementPage(onLogout: _logout);
    }
    return DashboardPage(onLogout: _logout, authUser: user);
  }
}
