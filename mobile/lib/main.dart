import 'package:flutter/material.dart';
import 'constants/api_constants.dart';
import 'services/api_service.dart';
import 'services/offline_sync_service.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/requests_list_screen.dart';
import 'screens/create_request_screen.dart';
import 'screens/suppliers_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/settings_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiService();
  await api.init();
  final offlineSync = OfflineSyncService();
  await offlineSync.init();
  runApp(const ProcureTrackApp());
}

class ProcureTrackApp extends StatelessWidget {
  const ProcureTrackApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Builder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({Key? key}) : super(key: key);

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final ApiService _api = ApiService();
  bool _isLoading = true;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    try {
      final user = await _api.getMe();
      if (mounted) {
        setState(() {
          _isAuthenticated = user != null;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isAuthenticated = false;
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 16),
              Text(
                "Loading ProcureTrack ERP...",
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isAuthenticated) {
      return LoginScreen(
        onLoginSuccess: () => setState(() => _isAuthenticated = true),
      );
    }

    return MainNavigationShell(
      onLogout: () => setState(() => _isAuthenticated = false),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  final VoidCallback onLogout;

  const MainNavigationShell({Key? key, required this.onLogout})
    : super(key: key);

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  final ApiService _api = ApiService();
  int _currentIndex = 0;
  String? _initialStageFilter;

  void _openRequestsWithFilter(String? stage) {
    setState(() {
      _initialStageFilter = stage;
      _currentIndex = 1; // Requests tab
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      DashboardScreen(
        onNavigateTab: (idx) => setState(() => _currentIndex = idx),
        onOpenRequestsWithFilter: _openRequestsWithFilter,
      ),
      RequestsListScreen(
        key: ValueKey(_initialStageFilter ?? "all"),
        initialStageFilter: _initialStageFilter,
      ),
      const SuppliersScreen(),
      SettingsScreen(onLogout: widget.onLogout),
    ];

    final isSiteEngineerOrAdmin =
        _api.currentUser?.role == 'onsite_team' ||
        _api.currentUser?.role == 'admin' ||
        _api.currentUser?.role == 'site_engineer';

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: pages),
      // Only show FAB on Requests list screen (_currentIndex == 1) to prevent covering Dashboard cards
      floatingActionButton: (isSiteEngineerOrAdmin && _currentIndex == 1)
          ? FloatingActionButton.extended(
              onPressed: () async {
                final res = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CreateRequestScreen(),
                  ),
                );
                if (res == true) {
                  setState(() {
                    _currentIndex = 1; // Switch to requests tab
                  });
                }
              },
              backgroundColor: AppColors.secondary,
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.add_circle, size: 20),
              label: const Text(
                "+ CREATE NEW MATERIAL REQUEST",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 0.5,
                ),
              ),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        backgroundColor: Colors.white,
        elevation: 4,
        indicatorColor: AppColors.primary.withValues(alpha: 0.12),
        onDestinationSelected: (idx) {
          setState(() {
            _initialStageFilter = null;
            _currentIndex = idx;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard, color: AppColors.primary),
            label: "Dashboard",
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment, color: AppColors.primary),
            label: "Requests",
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront, color: AppColors.primary),
            label: "Suppliers",
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings, color: AppColors.primary),
            label: "Settings",
          ),
        ],
      ),
    );
  }
}
