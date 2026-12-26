import 'package:flutter/material.dart';

import 'screens/login_screen.dart';
import 'screens/tickets_screen.dart';
import 'services/api_service.dart';

/// Clé de navigation globale : permet de revenir à l'écran de connexion depuis n'importe où
/// (par exemple quand la session expire).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  runApp(const PannesApp());
}

class PannesApp extends StatelessWidget {
  const PannesApp({super.key});

  @override
  Widget build(BuildContext context) {
    ApiService.instance.onSessionExpired = () {
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen(expired: true)),
        (route) => false,
      );
    };
    return MaterialApp(
      title: 'Diag-Sol',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE0A03C)),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE0A03C), brightness: Brightness.dark),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      themeMode: ThemeMode.system,
      home: const SplashScreen(),
    );
  }
}

/// Au démarrage : si un jeton est mémorisé on va directement à la liste.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final logged = await ApiService.instance.loadSession();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => logged ? const TicketsScreen() : const LoginScreen(),
    ));
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
