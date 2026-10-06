import 'package:flutter/material.dart';

/// "+12 XP" badge for result screens.
class XpChip extends StatelessWidget {
  const XpChip(this.xp, {super.key});

  final int xp;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '⭐ +$xp XP',
          style: const TextStyle(color: Color(0xFF7C3AED), fontWeight: FontWeight.w800, fontSize: 15),
        ),
      ),
    );
  }
}
