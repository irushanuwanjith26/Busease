import 'package:busease/data/models/user_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import '../../providers/auth_provider.dart';
import '../auth/verify_otp_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    _controller.forward();

    // Wait for initial animation
    Timer(const Duration(seconds: 3), () {
      _checkAndNavigate();
    });
  }

  void _checkAndNavigate() {
    if (!mounted) return;
    
    final authState = ref.read(authProvider);
    
    // If it's still loading (e.g. fetching Firestore data), we should wait
    if (authState.isLoading) {
      // Set up a one-time listener to wait for loading to finish
      late ProviderSubscription sub;
      sub = ref.listenManual(authProvider, (previous, next) {
        if (!next.isLoading) {
          sub.close();
          if (mounted) _handleAuthTransition(next);
        }
      });
      return;
    }
    
    _handleAuthTransition(authState);
  }

  void _handleAuthTransition(AsyncValue<UserModel?> authState) {
    if (!mounted) return;

    authState.when(
      data: (user) {
        if (user != null) {
          // Check if email is verified (either in Auth or Firestore)
          final fbUser = FirebaseAuth.instance.currentUser;
          final verified =
              (fbUser?.emailVerified ?? false) || user.isEmailVerified;

          if (!verified) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => VerifyOtpScreen(
                  email: user.email,
                  name: user.name,
                ),
              ),
            );
            return;
          }

          if (user.role == 'operator') {
            Navigator.of(context).pushReplacementNamed('/operator-dashboard');
          } else {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        } else {
          Navigator.of(context).pushReplacementNamed('/login');
        }
      },
      loading: () {
        // Technically shouldn't hit this because we check isLoading before calling this
      },
      error: (_, __) => Navigator.of(context).pushReplacementNamed('/login'),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2563EB),
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // App Icon
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // App Name
                Text(
                  'BusEase',
                  style: GoogleFonts.outfit(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),

                // Tagline
                Text(
                  'Your Journey, Simplified',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
                const SizedBox(height: 48),

                // Loading indicator
                const SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    strokeWidth: 3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
