import 'package:flutter/material.dart';

/// Gear selector widget (P R N D) styled with quiet neutral surfaces.
class GearSelectorWidget extends StatelessWidget {
  final String selectedGear;
  final Function(String) onGearChanged;
  final List<String> gears;

  /// Diameter of each circle or card size.
  final double circleSize;

  /// Font size for the gear letter.
  final double fontSize;

  /// Font weight for the gear letter.
  final FontWeight fontWeight;

  /// Layout direction for the gear items.
  final Axis direction;

  /// Whether to render as squircle cards / unified console card.
  final bool useCard;

  /// Explicit size for card mode (defaults to 40 on 4px grid).
  final double? cardSize;

  /// Border radius for card mode (defaults to 8 nested inside 12).
  final double? cardBorderRadius;

  const GearSelectorWidget({
    super.key,
    required this.selectedGear,
    required this.onGearChanged,
    this.gears = const ['P', 'R', 'N', 'D'],
    this.circleSize = 44,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w600,
    this.direction = Axis.horizontal,
    this.useCard = false,
    this.cardSize,
    this.cardBorderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final itemSize = useCard ? (cardSize ?? 40.0) : circleSize;
    final innerRadius = BorderRadius.circular(cardBorderRadius ?? 8.0);

    final activeBg =
        isLight ? const Color(0xFF2563EB) : const Color(0xFFF1F5F9);
    final activeTextClr = isLight ? Colors.white : const Color(0xFF0C0F14);
    final inactiveTextClr =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    final gearItems = gears.map((gear) {
      final isActive = gear == selectedGear;
      final textClr = isActive ? activeTextClr : inactiveTextClr;

      if (useCard) {
        return Padding(
          padding: direction == Axis.horizontal
              ? const EdgeInsets.symmetric(horizontal: 2)
              : const EdgeInsets.symmetric(vertical: 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onGearChanged(gear),
              borderRadius: innerRadius,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                width: itemSize,
                height: itemSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: innerRadius,
                  color: isActive ? activeBg : Colors.transparent,
                ),
                child: Text(
                  gear,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: textClr,
                  ),
                ),
              ),
            ),
          ),
        );
      } else {
        final inactiveFill = isLight
            ? const Color(0xFF0F172A).withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.06);

        return Padding(
          padding: direction == Axis.horizontal
              ? EdgeInsets.symmetric(horizontal: circleSize * 0.09)
              : EdgeInsets.symmetric(vertical: circleSize * 0.09),
          child: GestureDetector(
            onTap: () => onGearChanged(gear),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: itemSize,
              height: itemSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive ? activeBg : inactiveFill,
              ),
              child: Text(
                gear,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: textClr,
                ),
              ),
            ),
          ),
        );
      }
    }).toList();

    if (useCard) {
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isLight ? Colors.white : const Color(0xFF141922),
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
        child: Flex(
          direction: direction,
          mainAxisSize: MainAxisSize.min,
          children: gearItems,
        ),
      );
    }

    return Flex(
      direction: direction,
      mainAxisSize: MainAxisSize.min,
      children: gearItems,
    );
  }
}
