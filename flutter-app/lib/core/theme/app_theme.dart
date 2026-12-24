import 'package:flutter/material.dart';

/// Pawmi 设计系统 tokens —— 与 docs/01-PRD 第 8 节、prototype/index.html 一致。
/// 风格对标 Replika 截图：奶油白主按钮、藏青墨气泡、雾莓紫渐变罩、蓝调时刻蓝。
abstract final class PawmiColors {
  static const cream = Color(0xFFFFF7EE);
  static const paper = Color(0xFFFFFDF8);
  static const ink = Color(0xFF232A4D);
  static const blueHour = Color(0xFF3D63DD);
  static const blueDeep = Color(0xFF1D2F7A);
  static const gold = Color(0xFFD98A2B);
  static const muted = Color(0xFF9A8F77);
  static const line = Color(0xFFEDE0C8);
}

abstract final class PawmiRadius {
  static const pill = 99.0;
  static const card = 20.0;
  static const sheet = 28.0;
}

ThemeData pawmiTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: PawmiColors.blueHour,
    primary: PawmiColors.ink,
    surface: PawmiColors.cream,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: PawmiColors.cream,
    fontFamily: null, // 使用系统字体（含 PingFang SC / 思源黑体回退）
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: Colors.white,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PawmiColors.cream,
        foregroundColor: PawmiColors.ink,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(PawmiRadius.pill)),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
    ),
  );
}

/// 主页底部渐变罩（截图1/3 下半部雾莓紫）
const pawmiFadeGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0x00000000), Color(0x8C6B4A5E), Color(0xD946263A)],
  stops: [0.0, 0.55, 1.0],
);
