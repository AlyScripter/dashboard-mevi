import 'package:flutter/material.dart';
import '../../../../services/voice_navigation_service.dart';

/// Autonomous navigation HUD banner displayed below the speedometer.
class NavigationHudBanner extends StatelessWidget {
  const NavigationHudBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    return StreamBuilder<NavigationInstruction?>(
      stream: VoiceNavigationService().instructionStream,
      builder: (context, snapshot) {
        final instruction = snapshot.data;
        if (instruction == null) return const SizedBox.shrink();

        final color = instruction.isWarning
            ? const Color(0xFFDC2626)
            : instruction.bannerColor;

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) =>
              FadeTransition(opacity: anim, child: child),
          child: Container(
            key: ValueKey(instruction.text),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isLight ? Colors.white : const Color(0xFF141922),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isLight
                    ? const Color(0xFFE2E8F0)
                    : Colors.white.withValues(alpha: 0.08),
                width: 1.0,
              ),
              boxShadow: isLight
                  ? const [
                      BoxShadow(
                        color: Color(0x0A0F172A),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(instruction.icon, size: 14, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Text(
                  instruction.text,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isLight
                        ? const Color(0xFF0F172A)
                        : const Color(0xFFF1F5F9),
                  ),
                ),
                if (instruction.distanceText.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    instruction.distanceText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: color,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
