import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'dart:async';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_card_colors.dart';
import '../../../core/offline/offline_sync_service.dart';
import '../../../core/utils/formatters.dart';
import '../../expenses/presentation/expenses_page.dart';
import '../../history/data/history_repository.dart';
import '../../history/presentation/history_page.dart';
import '../../history/presentation/sale_detail_page.dart';
import '../../phones/presentation/phone_detail_page.dart';
import '../../phones/presentation/phones_page.dart';
import '../../products/presentation/products_page.dart' hide formatRupiah;
import '../../recaps/presentation/recaps_page.dart';
import '../../sales/presentation/sales_page.dart';
import '../../services/data/service_repository.dart';
import '../../services/presentation/service_detail_page.dart';
import '../../services/presentation/services_page.dart';
import '../../settings/data/store_settings_repository.dart';
import '../../settings/presentation/settings_page.dart';
import '../../topups/presentation/topups_page.dart';
import '../../vouchers/presentation/vouchers_page.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/employee_management_page.dart';
import '../data/api_connection_service.dart';
import '../data/dashboard_repository.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.onLogout, this.authUser});

  final Future<void> Function()? onLogout;
  final AuthUser? authUser;

  static const _backgroundColor = Color(0xFFF6F7FB);
  static const _primaryColor = Color(0xFF2563EB);
  static const _warningColor = Color(0xFFF97316);
  static const _dangerColor = Color(0xFFDC2626);
  static const _textColor = Color(0xFF111827);
  static const _mutedColor = Color(0xFF6B7280);

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _apiConnectionService = const ApiConnectionService();
  final _settingsRepository = const StoreSettingsRepository();
  ApiConnectionStatus _apiStatus = const ApiConnectionStatus.checking();
  int _refreshTick = 0;
  int _pendingSyncCount = 0;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  String _storeName = StoreSettings.defaults.storeName;

  @override
  void initState() {
    super.initState();
    _loadStoreSettings();
    _checkApiConnection();
    _refreshPendingOperations();
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      results,
    ) {
      if (results.any((result) => result != ConnectivityResult.none)) {
        _refreshPendingOperations(sync: true);
      }
    });
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  Future<void> _refreshPendingOperations({bool sync = false}) async {
    final userId = widget.authUser?.id;
    if (userId == null || userId.isEmpty) return;
    try {
      final service = OfflineSyncService.instance;
      final count = sync
          ? await service.flush(userId)
          : await service.pendingCount(userId);
      if (mounted) setState(() => _pendingSyncCount = count);
    } catch (_) {
      // A local database issue should not prevent normal dashboard use.
    }
  }

  Future<void> _loadStoreSettings() async {
    try {
      final settings = await _settingsRepository.load();
      if (!mounted) {
        return;
      }
      setState(() {
        _storeName = settings.storeName;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _storeName = StoreSettings.defaults.storeName;
      });
    }
  }

  Future<void> _checkApiConnection() async {
    setState(() {
      _apiStatus = const ApiConnectionStatus.checking();
    });

    final status = await _apiConnectionService.checkApiConnection();
    if (!mounted) {
      return;
    }

    setState(() {
      _apiStatus = status;
    });
    await _refreshPendingOperations(sync: true);
  }

  void _refreshDashboardData() {
    if (!mounted) {
      return;
    }
    setState(() {
      _refreshTick++;
    });
    _refreshPendingOperations(sync: true);
  }

  @override
  Widget build(BuildContext context) {
    final shortcuts = [
      _ShortcutItem(
        'Penjualan',
        Icons.point_of_sale_outlined,
        AppCardColors.blue,
        AppCardColors.accents[0],
      ),
      _ShortcutItem(
        'Menu Kasir',
        Icons.shopping_cart_checkout_outlined,
        AppCardColors.teal,
        AppCardColors.accents[1],
      ),
      _ShortcutItem(
        'Servis HP',
        Icons.build_outlined,
        AppCardColors.violet,
        AppCardColors.accents[2],
      ),
      _ShortcutItem(
        'Jual Beli HP',
        Icons.phone_android_outlined,
        AppCardColors.orange,
        AppCardColors.accents[3],
      ),
      _ShortcutItem(
        'Pengeluaran',
        Icons.payments_outlined,
        AppCardColors.rose,
        AppCardColors.accents[5],
      ),
      _ShortcutItem(
        'Barang',
        Icons.inventory_2_outlined,
        AppCardColors.green,
        AppCardColors.accents[4],
      ),
      _ShortcutItem(
        'Voucher',
        Icons.confirmation_number_outlined,
        AppCardColors.amber,
        AppCardColors.accents[7],
      ),
      _ShortcutItem(
        'Pulsa & Top Up',
        Icons.sim_card_outlined,
        AppCardColors.cyan,
        AppCardColors.accents[6],
      ),
      _ShortcutItem(
        'Riwayat',
        Icons.history_outlined,
        AppCardColors.slate,
        AppCardColors.accents[9],
      ),
      if (widget.authUser?.role == 'owner')
        _ShortcutItem(
          'Karyawan',
          Icons.groups_outlined,
          AppCardColors.indigo,
          AppCardColors.accents[8],
        ),
      if (widget.authUser?.role != 'employee')
        _ShortcutItem(
          'Rekap',
          Icons.summarize_outlined,
          AppCardColors.violet,
          AppCardColors.accents[2],
        ),
    ];

    final isOwner = widget.authUser?.role != 'employee';
    final overviewColumn = <Widget>[
      if (isOwner)
        _FinanceSummarySection(key: ValueKey('summary-$_refreshTick')),
      const _ActiveServiceCard(),
      if (isOwner) _SalesChartPlaceholder(key: ValueKey('chart-$_refreshTick')),
    ];
    final activityColumn = <Widget>[
      _LowStockSection(key: ValueKey('stock-$_refreshTick')),
      _RecentTransactionsSection(key: ValueKey('recent-$_refreshTick')),
    ];

    return Scaffold(
      backgroundColor: DashboardPage._backgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, pageConstraints) {
            final isWide = pageConstraints.maxWidth >= 760;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                isWide ? 24 : 16,
                12,
                isWide ? 24 : 16,
                24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DashboardHeader(
                    storeName: _storeName,
                    apiStatus: _apiStatus,
                    onRefresh: _checkApiConnection,
                    onLogout: widget.onLogout,
                    pendingSyncCount: _pendingSyncCount,
                    onOpenSettings: widget.authUser?.role == 'employee'
                        ? null
                        : () async {
                            final changed = await Navigator.of(context)
                                .push<bool>(
                                  MaterialPageRoute<bool>(
                                    builder: (context) => const SettingsPage(),
                                  ),
                                );
                            if (changed == true) {
                              await _loadStoreSettings();
                            }
                          },
                  ),
                  const SizedBox(height: 16),
                  _ShortcutGrid(items: shortcuts),
                  const SizedBox(height: 16),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: _withSectionSpacing(overviewColumn),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            children: _withSectionSpacing(activityColumn),
                          ),
                        ),
                      ],
                    )
                  else
                    ..._withSectionSpacing([
                      ...overviewColumn,
                      ...activityColumn,
                    ]),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _withSectionSpacing(List<Widget> sections) => [
    for (var index = 0; index < sections.length; index++) ...[
      if (index > 0) const SizedBox(height: 16),
      sections[index],
    ],
  ];
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.storeName,
    required this.apiStatus,
    required this.onRefresh,
    required this.onLogout,
    required this.pendingSyncCount,
    required this.onOpenSettings,
  });

  final String storeName;
  final ApiConnectionStatus apiStatus;
  final VoidCallback onRefresh;
  final Future<void> Function()? onLogout;
  final int pendingSyncCount;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final statusColor = apiStatus.message == 'Memeriksa koneksi...'
        ? const Color(0xFFFFD166)
        : apiStatus.isConnected
        ? const Color(0xFF8BE0B0)
        : const Color(0xFFFFA3A3);

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 14, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D4ED8), Color(0xFF2563EB), Color(0xFF3B82F6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: DashboardPage._primaryColor.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DASHBOARD TOKO',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      storeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                ),
              ),
              _HeaderActionButton(
                icon: Icons.sync_rounded,
                tooltip: 'Cek koneksi API',
                onPressed: onRefresh,
              ),
              const SizedBox(width: 7),
              if (onOpenSettings != null) ...[
                const SizedBox(width: 7),
                _HeaderActionButton(
                  icon: Icons.settings_outlined,
                  tooltip: 'Pengaturan',
                  onPressed: onOpenSettings!,
                ),
              ],
              if (onLogout != null) ...[
                const SizedBox(width: 7),
                _HeaderActionButton(
                  icon: Icons.logout_rounded,
                  tooltip: 'Keluar',
                  onPressed: onLogout!,
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      apiStatus.message,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (apiStatus.apiVersion != null)
                Text(
                  'API v${apiStatus.apiVersion}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (pendingSyncCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEDD5),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    '$pendingSyncCount transaksi menunggu sinkronisasi',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF9A3412),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.white.withValues(alpha: 0.16),
        minimumSize: const Size(40, 40),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

class _ShortcutGrid extends StatelessWidget {
  const _ShortcutGrid({required this.items});

  final List<_ShortcutItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760
            ? 6
            : constraints.maxWidth >= 560
            ? 5
            : 4;
        final aspectRatio = columns == 4 ? 0.92 : 1.08;
        return GridView.builder(
          itemCount: items.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: aspectRatio,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            final foreground = AppCardColors.onAccent(item.accentColor);

            return Material(
              color: item.accentColor,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  final navigator = Navigator.of(context);
                  final dashboardState = context
                      .findAncestorStateOfType<_DashboardPageState>();
                  if (item.label == 'Penjualan') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const SalesPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Servis HP') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const ServicesPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Jual Beli HP') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const PhonesPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Pengeluaran') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const ExpensesPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Voucher') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const VouchersPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Pulsa & Top Up') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const TopupsPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Menu Kasir') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) =>
                            const HistoryPage(menuKasir: true),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Barang') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const ProductsPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Riwayat') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const HistoryPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Rekap') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const RecapsPage(),
                      ),
                    );
                    dashboardState?._refreshDashboardData();
                    return;
                  }

                  if (item.label == 'Karyawan') {
                    await navigator.push(
                      MaterialPageRoute<void>(
                        builder: (context) => const EmployeeManagementPage(),
                      ),
                    );
                    return;
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 10,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: foreground.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(item.icon, color: foreground, size: 21),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ActiveServiceCard extends StatefulWidget {
  const _ActiveServiceCard();

  @override
  State<_ActiveServiceCard> createState() => _ActiveServiceCardState();
}

class _ActiveServiceCardState extends State<_ActiveServiceCard> {
  final _repository = const ServiceRepository();

  List<ServiceJob> _services = [];
  String? _error;
  bool _isLoading = true;
  ServiceStatus _selectedStatus = ServiceStatus.waiting;

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  Future<void> _loadServices() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final services = await _repository.fetchServices();
      if (!mounted) {
        return;
      }
      setState(() {
        _services = services
            .where((service) => service.status == _selectedStatus)
            .take(5)
            .toList();
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (error) {
      _setError('Gagal memuat servis aktif: $error');
    }
  }

  void _setError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
      _error = message;
    });
  }

  Future<void> _openDetail(ServiceJob service) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ServiceDetailPage(serviceId: service.id),
      ),
    );
    await _loadServices();
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Servis Aktif',
      child: Builder(
        builder: (context) {
          if (!_isLoading && _error == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<ServiceStatus>(
                  segments: const [
                    ButtonSegment(
                      value: ServiceStatus.waiting,
                      label: Text('Menunggu'),
                    ),
                    ButtonSegment(
                      value: ServiceStatus.working,
                      label: Text('Dikerjakan'),
                    ),
                  ],
                  selected: {_selectedStatus},
                  showSelectedIcon: false,
                  onSelectionChanged: (selected) => setState(() {
                    _selectedStatus = selected.first;
                    _loadServices();
                  }),
                ),
                const SizedBox(height: 12),
                _buildServiceContent(),
              ],
            );
          }
          return _buildServiceContent();
        },
      ),
    );
  }

  Widget _buildServiceContent() {
    if (_isLoading) {
      return const SizedBox(
        height: 80,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return _DashboardErrorState(message: _error!, onRetry: _loadServices);
    }
    if (_services.isEmpty) {
      return const _EmptyState(message: 'Belum ada servis aktif.');
    }
    return Column(
      children: List.generate(_services.length, (index) {
        final service = _services[index];
        return Column(
          children: [
            _ActiveServiceTile(
              service: service,
              onTap: () => _openDetail(service),
            ),
            if (index != _services.length - 1)
              Divider(
                height: 18,
                color: const Color(0xFF14B8A6).withValues(alpha: 0.45),
              ),
          ],
        );
      }),
    );
  }
}

class _ActiveServiceTile extends StatelessWidget {
  const _ActiveServiceTile({required this.service, required this.onTap});

  final ServiceJob service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const cardColor = Color(0xFF14B8A6);
    final foreground = AppCardColors.onAccent(cardColor);
    return Material(
      color: cardColor,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: foreground.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.build_outlined, color: foreground, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.deviceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${service.serviceName} - ${service.status.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: foreground.withValues(alpha: 0.82),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Sisa ${formatRupiah(service.remainingPayment)}',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FinanceSummarySection extends StatefulWidget {
  const _FinanceSummarySection({super.key});

  @override
  State<_FinanceSummarySection> createState() => _FinanceSummarySectionState();
}

class _FinanceSummarySectionState extends State<_FinanceSummarySection> {
  final _repository = const DashboardRepository();
  DashboardSummary? _summary;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = (await _repository.fetchDashboard()).summary;
      if (mounted) {
        setState(() {
          _summary = summary;
          _loading = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat ringkasan: $error';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Ringkasan Hari Ini',
      child: _loading
          ? const SizedBox(
              height: 72,
              child: Center(child: CircularProgressIndicator()),
            )
          : _error != null
          ? _DashboardErrorState(message: _error!, onRetry: _load)
          : LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 12.0;
                final columns = constraints.maxWidth >= 540 ? 4 : 2;
                final metricWidth =
                    (constraints.maxWidth - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _SummaryMetric(
                      label: 'Omzet',
                      value: _summary!.omzet,
                      width: metricWidth,
                    ),
                    if (ApiClient.isOwner)
                      _SummaryMetric(
                        label: 'Keuntungan',
                        value: _summary!.grossProfit,
                        width: metricWidth,
                      ),
                    _SummaryMetric(
                      label: 'Pengeluaran',
                      value: _summary!.expenses,
                      width: metricWidth,
                    ),
                    if (ApiClient.isOwner)
                      _SummaryMetric(
                        label: 'Laba Bersih',
                        value: _summary!.netProfit,
                        width: metricWidth,
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.width,
  });

  final String label;
  final int value;
  final double width;

  @override
  Widget build(BuildContext context) {
    final color = switch (label) {
      'Omzet' => AppCardColors.accents[0],
      'Keuntungan' => AppCardColors.accents[4],
      'Pengeluaran' => AppCardColors.accents[3],
      _ => AppCardColors.accents[2],
    };
    final foreground = AppCardColors.onAccent(color);
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: foreground.withValues(alpha: 0.82),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatRupiah(value),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LowStockSection extends StatefulWidget {
  const _LowStockSection({super.key});

  @override
  State<_LowStockSection> createState() => _LowStockSectionState();
}

class _LowStockSectionState extends State<_LowStockSection> {
  final _repository = const DashboardRepository();

  List<DashboardLowStockProduct> _products = [];
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLowStock();
  }

  Future<void> _loadLowStock() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final products = await _repository.fetchLowStock();
      if (!mounted) {
        return;
      }
      setState(() {
        _products = products.take(5).toList();
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (error) {
      _setError('Gagal memuat stok menipis: $error');
    }
  }

  void _setError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Stok Menipis',
      child: Builder(
        builder: (context) {
          if (_isLoading) {
            return const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (_error != null) {
            return _DashboardErrorState(
              message: _error!,
              onRetry: _loadLowStock,
            );
          }
          if (_products.isEmpty) {
            return const _EmptyState(message: 'Tidak ada stok menipis.');
          }
          return Column(
            children: List.generate(_products.length, (index) {
              final product = _products[index];
              return Column(
                children: [
                  _LowStockTile(product: product),
                  if (index != _products.length - 1) const Divider(height: 18),
                ],
              );
            }),
          );
        },
      ),
    );
  }
}

class _LowStockTile extends StatelessWidget {
  const _LowStockTile({required this.product});

  final DashboardLowStockProduct product;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: DashboardPage._warningColor.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.warehouse_outlined,
            color: DashboardPage._warningColor,
            size: 21,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: DashboardPage._textColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                product.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: DashboardPage._mutedColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '${product.stock}/${product.minimumStock} ${product.unit}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: DashboardPage._warningColor,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _RecentTransactionsSection extends StatefulWidget {
  const _RecentTransactionsSection({super.key});

  @override
  State<_RecentTransactionsSection> createState() =>
      _RecentTransactionsSectionState();
}

class _RecentTransactionsSectionState
    extends State<_RecentTransactionsSection> {
  final _repository = const HistoryRepository();

  List<HistoryItem> _transactions = [];
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRecentTransactions();
  }

  Future<void> _loadRecentTransactions() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final transactions = await _repository.fetchHistoryItems();
      if (!mounted) {
        return;
      }
      setState(() {
        _transactions = transactions.take(5).toList();
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (error) {
      _setError('Gagal memuat transaksi terbaru: $error');
    }
  }

  void _setError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
      _error = message;
    });
  }

  void _openDetail(HistoryItem item) {
    if (item.type == HistoryType.sale) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => SaleDetailPage(saleId: item.id),
        ),
      );
      return;
    }
    if (item.type == HistoryType.service) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => ServiceDetailPage(serviceId: item.id),
        ),
      );
      return;
    }
    if (item.type == HistoryType.expense) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (context) => const ExpensesPage()),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PhoneDetailPage(phoneId: item.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Transaksi Terbaru',
      child: Builder(
        builder: (context) {
          if (_isLoading) {
            return const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            );
          }

          if (_error != null) {
            return _DashboardErrorState(
              message: _error!,
              onRetry: _loadRecentTransactions,
            );
          }

          if (_transactions.isEmpty) {
            return const _EmptyState(message: 'Belum ada transaksi.');
          }

          return Column(
            children: List.generate(_transactions.length, (index) {
              final item = _transactions[index];
              return Column(
                children: [
                  _RecentTransactionTile(
                    item: item,
                    onTap: () => _openDetail(item),
                  ),
                  if (index != _transactions.length - 1)
                    const Divider(height: 18),
                ],
              );
            }),
          );
        },
      ),
    );
  }
}

class _RecentTransactionTile extends StatelessWidget {
  const _RecentTransactionTile({required this.item, required this.onTap});

  final HistoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cardColor = switch (item.type) {
      HistoryType.service => AppCardColors.accents[1],
      HistoryType.phone => AppCardColors.accents[2],
      HistoryType.expense => AppCardColors.accents[3],
      HistoryType.sale => AppCardColors.accents[0],
    };
    final foreground = AppCardColors.onAccent(cardColor);
    final icon = switch (item.type) {
      HistoryType.service => Icons.build_outlined,
      HistoryType.phone => Icons.phone_android_outlined,
      HistoryType.expense => Icons.payments_outlined,
      HistoryType.sale => Icons.point_of_sale_outlined,
    };
    return Material(
      color: cardColor,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: foreground.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: foreground, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.type.label} - ${formatShortDateTime(item.date)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: foreground.withValues(alpha: 0.82),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                formatRupiah(item.amount),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardErrorState extends StatelessWidget {
  const _DashboardErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DashboardPage._dangerColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: DashboardPage._dangerColor.withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: DashboardPage._dangerColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_outlined),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

class _SalesChartPlaceholder extends StatefulWidget {
  const _SalesChartPlaceholder({super.key});

  @override
  State<_SalesChartPlaceholder> createState() => _SalesChartPlaceholderState();
}

class _SalesChartPlaceholderState extends State<_SalesChartPlaceholder> {
  final _repository = const DashboardRepository();

  List<DashboardChartPoint> _points = [];
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadChart();
  }

  Future<void> _loadChart() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final snapshot = await _repository.fetchDashboard(
        from: today.subtract(const Duration(days: 6)),
        to: DateTime(now.year, now.month, now.day, 23, 59, 59),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _points = snapshot.salesChart.take(7).toList();
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (error) {
      _setError('Gagal memuat grafik: $error');
    }
  }

  void _setError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Grafik Penjualan',
      child: Builder(
        builder: (context) {
          if (_isLoading) {
            return const SizedBox(
              height: 90,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (_error != null) {
            return _DashboardErrorState(message: _error!, onRetry: _loadChart);
          }
          if (_points.isEmpty) {
            return const _EmptyState(message: 'Data penjualan belum tersedia.');
          }
          return _SalesBarChart(points: _points);
        },
      ),
    );
  }
}

class _SalesBarChart extends StatelessWidget {
  const _SalesBarChart({required this.points});

  final List<DashboardChartPoint> points;

  @override
  Widget build(BuildContext context) {
    final maxAmount = points
        .map((point) => point.omzet)
        .fold<int>(0, (max, amount) => amount > max ? amount : max);
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: points.map((point) {
          final factor = maxAmount == 0 ? 0.0 : point.omzet / maxAmount;
          final height = 24 + (82 * factor);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatRupiah(point.omzet),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: DashboardPage._mutedColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: height,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: DashboardPage._primaryColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _shortDay(point.day),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: DashboardPage._mutedColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  String _shortDay(String day) {
    if (day.length >= 10) {
      return day.substring(5);
    }
    return day;
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DashboardPage._backgroundColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: DashboardPage._mutedColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accentColor = switch (title) {
      'Ringkasan Hari Ini' => const Color(0xFF2563EB),
      'Servis Aktif' => AppCardColors.accents[1],
      'Grafik Penjualan' => AppCardColors.accents[2],
      'Stok Menipis' => AppCardColors.accents[3],
      'Transaksi Terbaru' => AppCardColors.accents[5],
      _ => Colors.transparent,
    };
    final cardBackground = accentColor == Colors.transparent
        ? Colors.white
        : Color.lerp(accentColor, Colors.white, 0.45)!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: accentColor == Colors.transparent
            ? null
            : Border.all(color: accentColor, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: DashboardPage._textColor,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ShortcutItem {
  const _ShortcutItem(
    this.label,
    this.icon,
    this.backgroundColor,
    this.accentColor,
  );

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color accentColor;
}
