import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Center on car button.
class CenterOnCarButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String tooltip;
  final double? iconSize;
  final double? size;
  final Color? color;

  const CenterOnCarButton({
    super.key,
    this.onPressed,
    this.tooltip = 'Center on car',
    this.iconSize,
    this.size,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    final bgColor = isLight ? Colors.white : const Color(0xFF141922);
    final borderColor = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final defaultIconColor = isLight
        ? const Color(0xFF2563EB)
        : const Color(0xFF60A5FA);

    // Responsive sizing for Full HD
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isFullHD = screenWidth >= 1900 && screenHeight >= 1000;

    final buttonSize = size ?? (isFullHD ? 44.0 : 40.0);
    final icon = iconSize ?? (isFullHD ? 18.0 : 16.0);
    final iconColor = color ?? defaultIconColor;
    const borderRadiusValue = 12.0;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadiusValue),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(borderRadiusValue),
          onTap: onPressed,
          child: Container(
            width: buttonSize,
            height: buttonSize,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(borderRadiusValue),
              border: Border.all(color: borderColor, width: 1.0),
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
            alignment: Alignment.center,
            child: Icon(LucideIcons.crosshair, size: icon, color: iconColor),
          ),
        ),
      ),
    );
  }
}
