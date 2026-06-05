// lib/main.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'data/services/notification_service.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/auth/register_screen.dart';
import 'presentation/screens/home/home_screen.dart';
import 'presentation/screens/search/search_results_screen.dart';
import 'presentation/screens/booking/seat_selection_screen.dart';
import 'presentation/screens/booking/passenger_details_screen.dart';
import 'presentation/screens/booking/payment_screen.dart';
import 'presentation/screens/booking/booking_confirmation_screen.dart';
import 'presentation/screens/booking/booking_history_screen.dart';
import 'presentation/screens/booking/ticket_detail_screen.dart';
import 'presentation/screens/profile/profile_screen.dart';
import 'presentation/screens/dashboard/operator_dashboard_screen.dart';
import 'presentation/screens/notification/notification_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  await dotenv.load(fileName: ".env");

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize notification service
  await NotificationService.initialize();

  runApp(
    const ProviderScope(
      child: BusEaseApp(),
    ),
  );
}

class BusEaseApp extends StatelessWidget {
  const BusEaseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BusEase',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/home': (context) => const HomeScreen(),
        '/search-results': (context) {
          final args = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>;
          return SearchResultsScreen(
            origin: args['origin'],
            destination: args['destination'],
            date: args['date'],
          );
        },
        '/seat-selection': (context) {
          final args = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>;
          return SeatSelectionScreen(scheduleId: args['scheduleId']);
        },
        '/passenger-details': (context) {
          final args = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>;
          return PassengerDetailsScreen(
            scheduleId: args['scheduleId'],
            seatNumbers: args['seatNumbers'],
            totalAmount: args['totalAmount'],
          );
        },
        '/payment': (context) {
          final args = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>;
          return PaymentScreen(
            bookingId: args['bookingId'],
            amount: args['amount'],
          );
        },
        '/booking-confirmation': (context) {
          final args = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>;
          return BookingConfirmationScreen(bookingId: args['bookingId']);
        },
        '/booking-history': (context) => const BookingHistoryScreen(),
        '/ticket-detail': (context) {
          final args = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>;
          return TicketDetailScreen(bookingId: args['bookingId']);
        },
        '/profile': (context) => const ProfileScreen(),
        '/operator-dashboard': (context) => const OperatorDashboardScreen(),
        '/notifications': (context) => const NotificationScreen(),
      },
    );
  }
}
