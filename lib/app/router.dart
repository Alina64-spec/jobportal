import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/auth_listenable.dart';

// Auth screens
import '../features/auth/splash_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/auth/forgot_password_screen.dart';

// App screens
import '../features/home/home_screen.dart';
import '../features/portfolio/portfolio_flow_screen.dart';
import '../features/jobs/jobs_screen.dart'; // ✅ create this file
import '../features/jobs/saved_jobs_screen.dart';
import '../features/jobs/applied_jobs_screen.dart';
import '../features/jobs/applied_job_detail_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/jobs/job_detail_screen.dart';



// TODO: replace placeholders with real screens later

final GlobalKey<NavigatorState> rootNavKey =
GlobalKey<NavigatorState>(debugLabel: 'root');

final GoRouter appRouter = GoRouter(
  navigatorKey: rootNavKey,
  initialLocation: '/splash',

  // ✅ Re-run redirect when auth changes
  refreshListenable: GoRouterRefreshStream(
    FirebaseAuth.instance.authStateChanges(),
  ),

  redirect: (context, state) {
    final user = FirebaseAuth.instance.currentUser;
    final location = state.uri.toString();

    final isSplash = location == '/splash';

    final isAuthRoute = location == '/login' ||
        location == '/signup' ||
        location == '/forgot';

    final loggedIn = user != null;

    // Keep splash always accessible
    if (isSplash) return null;

    // Not logged in -> block protected routes
    if (!loggedIn && !isAuthRoute) return '/login';

    // Logged in -> block auth routes
    if (loggedIn && isAuthRoute) return '/home';

    return null;
  },

  routes: [
    // ----- AUTH -----
    GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
    GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
    GoRoute(path: '/signup', builder: (_, __) => const SignupScreen()),
    GoRoute(path: '/forgot', builder: (_, __) => const ForgotPasswordScreen()),

    // ----- APP -----
    GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),

    GoRoute(path: '/portfolio', builder: (_, __) => const PortfolioFlowScreen()),

    GoRoute(path: '/jobs', builder: (_, __) => const JobsScreen()),

    GoRoute(
      path: '/saved',
      builder: (_, __) => const SavedJobsScreen(),
    ),
    GoRoute(
      path: '/applied',
      builder: (_, __) => const AppliedJobsScreen(),
    ),
    GoRoute(
      path: '/applied/:id',
      builder: (context, state) {
        final id = state.pathParameters['id']!;
        return AppliedJobDetailScreen(applicationId: id);
      },
    ),
    GoRoute(
      path: '/profile',
      builder: (_, __) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/job/:id',
      builder: (context, state) {
        final id = state.pathParameters['id']!;
        return JobDetailScreen(jobId: id);
      },
    ),

  ],
);

class _PlaceholderScreen extends StatelessWidget {
  final String title;
  const _PlaceholderScreen({required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text('$title screen coming soon ✅')),
    );
  }
}
