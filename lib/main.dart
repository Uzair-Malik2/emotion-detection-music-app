import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import '_HomeScreenState.dart'; // Keep your original HomeScreen state

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with platform-specific options
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // One-liner check: prints Firebase project ID to terminal
  print('✅ Firebase linked! Project ID: ${Firebase.app().options.projectId}');

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MoodTunes',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.dark(
          primary: const Color(0xFFE60023),
          secondary: const Color(0xFF6C63FF),
          tertiary: const Color(0xFF4ECDC4),
          surface: Colors.black.withOpacity(0.7),
          background: Colors.black,
        ),
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingScreen();
          }

          if (snapshot.hasData) {
            return const HomeScreen();
          }

          return const AppGradientWrapper(child: LoginPage());
        },
      ),
      routes: {
        '/login': (context) => const AppGradientWrapper(child: LoginPage()),
        '/signup': (context) => const AppGradientWrapper(child: SignupPage()),
        '/home': (context) => const HomeScreen(),
      },
    );
  }
}

class AppGradientWrapper extends StatelessWidget {
  final Widget child;
  final String? mood;

  const AppGradientWrapper({super.key, required this.child, this.mood});

  LinearGradient _getGradient() {
    if (child is LoginPage || child is SignupPage) {
      return const LinearGradient(
        colors: [Color(0xFF3A0CA3), Color(0xFF7209B7), Color(0xFF4361EE)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }

    switch (mood?.toLowerCase()) {
      case 'happy':
        return const LinearGradient(
          colors: [Color(0xFFFFD166), Color(0xFFFF6B6B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'sad':
        return const LinearGradient(
          colors: [Color(0xFF6C63FF), Color(0xFFA5A6FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'calm':
        return const LinearGradient(
          colors: [Color(0xFF4ECDC4), Color(0xFFC7F9CC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'energetic':
        return const LinearGradient(
          colors: [Color(0xFFFF6B6B), Color(0xFFFFE66D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'romantic':
        return const LinearGradient(
          colors: [Color(0xFFE60023), Color(0xFFFF6B9D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      default:
        return const LinearGradient(
          colors: [Color(0xFF3A0CA3), Color(0xFF7209B7), Color(0xFF4361EE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Container(
        decoration: BoxDecoration(gradient: _getGradient()),
        child: SafeArea(child: child),
      ),
    );
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppGradientWrapper(
      child: Center(child: CircularProgressIndicator(color: Colors.white)),
    );
  }
}
