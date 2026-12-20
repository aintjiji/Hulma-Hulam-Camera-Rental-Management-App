import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'auth_store.dart';
import 'firebase_options.dart';
import 'screens/auth_screens.dart';
import 'screens/calendar_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/rentals_screen.dart';
import 'screens/reports_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    final auth = await AuthStore.load();
    runApp(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthStore>.value(value: auth),
      ],
      child: const SessionHost(child: HulmaApp()),
    ));
  } catch (e, st) {
    debugPrint('Startup failed: $e\n$st');
    runApp(StartupError(message: '$e'));
  }
}

/// Shown instead of a frozen splash screen when startup fails.
class StartupError extends StatelessWidget {
  final String message;
  const StartupError({super.key, required this.message});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: kCrimson),
                  const SizedBox(height: 12),
                  const Text('The app could not start',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
                  Text(message, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Provides the AppStore for the signed-in user. It sits above MaterialApp so
/// pushed routes can use it, and is rebuilt whenever the user changes.
class SessionHost extends StatelessWidget {
  final Widget child;
  const SessionHost({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final u = context.select<AuthStore, AppUser?>((a) => a.user);
    return ChangeNotifierProvider<AppStore>(
      key: ValueKey(u?.uid ?? 'signed-out'),
      create: (_) => AppStore(
          uid: u?.uid, actorName: u?.name ?? '', actorEmail: u?.email ?? '', seed: false),
      child: child,
    );
  }
}

class HulmaApp extends StatelessWidget {
  const HulmaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'HULMA HULAM',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AuthGate(),
      );
}

/// Shows the app when signed in, otherwise the login screen.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) =>
      context.watch<AuthStore>().isSignedIn ? const HomeShell() : const LoginScreen();
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  static const _pages = [
    InventoryScreen(),
    CalendarScreen(),
    RentalsScreen(),
    ReportsScreen(),
  ];

  @override
  Widget build(BuildContext context) => AppBackdrop(
        child: Scaffold(
          body: SafeArea(bottom: false, child: IndexedStack(index: _index, children: _pages)),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'Inventory'),
              NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Calendar'),
              NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Rentals'),
              NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Reports'),
            ],
          ),
        ),
      );
}
