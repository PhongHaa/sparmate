import 'package:flutter/material.dart';

import '../config/env.dart';

/// Ảnh đại diện: dùng ảnh nếu có, nếu không thì gradient + chữ cái đầu.
class FighterAvatar extends StatelessWidget {
  const FighterAvatar({
    super.key,
    required this.seed,
    required this.name,
    this.photoUrl,
    this.radius = 28,
  });

  final String seed;
  final String name;
  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = Env.media(photoUrl);
    return CircleAvatar(
      radius: radius,
      backgroundColor: gradientFor(seed).colors.first,
      foregroundImage: url != null && url.isNotEmpty ? NetworkImage(url) : null,
      child: Text(
        initials(name),
        style: TextStyle(fontSize: radius * 0.68, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: Colors.white),
      ),
    );
  }

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
  }

  static const _palettes = [
    [Color(0xFFFF3B30), Color(0xFFFF9500)], // red → orange
    [Color(0xFF5856D6), Color(0xFFAF52DE)], // indigo → purple
    [Color(0xFF007AFF), Color(0xFF32ADE6)], // blue → cyan
    [Color(0xFF34C759), Color(0xFF00C7BE)], // green → mint
    [Color(0xFFFF2D55), Color(0xFFFF9500)], // pink → orange
    [Color(0xFFFF9500), Color(0xFFFFCC00)], // orange → yellow
  ];

  static LinearGradient gradientFor(String seed) {
    final palette = _palettes[seed.hashCode.abs() % _palettes.length];
    return LinearGradient(colors: palette, begin: Alignment.topLeft, end: Alignment.bottomRight);
  }
}
