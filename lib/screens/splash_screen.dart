import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_navigator.dart';
import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../services/pending_deep_link.dart';
import '../widgets/agrithai_brand.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future<void>.delayed(const Duration(seconds: 2));
    final NavigatorState? nav = appNavigatorKey.currentState;
    if (nav == null) return;
    final String? pending = PendingDeepLink.takeListingId();
    final User? user = FirebaseAuth.instance.currentUser;
    final String target = user == null ? '/login' : '/home';
    await nav.pushReplacementNamed(target);
    if (pending != null) {
      if (user != null) {
        nav.pushNamed('/listing-detail', arguments: pending);
      } else {
        PendingDeepLink.setListingId(pending);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Image.asset(
              'assets/images/agrithai_logo.png',
              height: 120,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.eco_rounded,
                size: 92,
                color: AppColors.primaryGreen,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const AgrithaiBuffaloMark(
                  size: 28,
                  color: AppColors.primaryGreen,
                ),
                const SizedBox(width: 10),
                Text(
                  AppText.t(context, 'AgriThai', 'AgriThai'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryGreen,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
