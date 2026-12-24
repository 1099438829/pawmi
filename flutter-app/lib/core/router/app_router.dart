import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/ar/ar_screen.dart';
import '../../features/dressup/dressup_screen.dart';
import '../../features/gift/gift_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/onboarding/onboarding_screens.dart';
import '../../features/plans/plans_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/shop/shop_screen.dart';

/// 路由表（docs/01 第 2.1 节页面清单 U1–U15 的脚手架实现）。
final appRouter = GoRouter(
  initialLocation: '/welcome',
  routes: [
    GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
    GoRoute(
      path: '/onboarding/species',
      builder: (_, __) => const ChooseSpeciesScreen(),
    ),
    GoRoute(
      path: '/onboarding/persona',
      builder: (_, __) => const ChoosePersonaScreen(),
    ),
    GoRoute(
      path: '/onboarding/name',
      builder: (_, __) => const NamePetScreen(),
    ),
    GoRoute(
      path: '/onboarding/outfit',
      builder: (_, __) => const ChooseOutfitScreen(),
    ),
    GoRoute(
      path: '/onboarding/preparing',
      builder: (_, __) => const PreparingScreen(),
    ),
    GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
    GoRoute(path: '/dressup', builder: (_, __) => const DressUpScreen()),
    GoRoute(path: '/shop', builder: (_, __) => const ShopScreen()),
    GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
    GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
    GoRoute(path: '/gift', builder: (_, __) => const GiftScreen()),
    GoRoute(path: '/ar', builder: (_, __) => const ArScreen()),
    GoRoute(path: '/plans', builder: (_, __) => const PlansScreen()),
  ],
  errorBuilder: (_, state) =>
      Scaffold(body: Center(child: Text('页面不存在：${state.uri}'))),
);
