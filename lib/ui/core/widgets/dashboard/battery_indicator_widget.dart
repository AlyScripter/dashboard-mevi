import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Top-of-panel stats row: Battery + Estimated range on battery.
class BatteryIndicatorWidget extends StatelessWidget {
  final double batteryPercent;
  final VoidCallback? onTap;
  final double? distanceMeters;
  final double? distanceKm;

  final bool asCard;

  const BatteryIndicatorWidget({
    super.key,
    required this.batteryPercent,
    this.onTap,
    this.distanceMeters,
    this.distanceKm,
    this.asCard = false,
  });

  @override
  Widget build(BuildContext context) {
    final String remainKmText;
    final double distPercent;

    if (distanceKm != null) {
      final km = distanceKm!;
      remainKmText =
          '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} km';
      // Full capacity 60 km (48V × 100Ah = 4,800 Wh / 80 Wh/km = 60 km)
      distPercent = (km / 60.0).clamp(0.0, 1.0);
    } else if (distanceMeters != null) {
      final km = distanceMeters! / 1000.0;
      remainKmText = '${km.toStringAsFixed(1)} km';
      distPercent = (km / 10.0).clamp(0.0, 1.0);
    } else {
      final remainKm = (batteryPercent * 60.0).clamp(0.0, 999.0);
      remainKmText =
          '${remainKm.toStringAsFixed(remainKm.truncateToDouble() == remainKm ? 0 : 1)} km';
      distPercent = batteryPercent.clamp(0.0, 1.0);
    }

    final isLight = Theme.of(context).brightness == Brightness.light;

    final statRow = Row(
      children: [
        Expanded(
          child: _StatBar(
            icon: LucideIcons.batteryCharging,
            label: 'Battery',
            valueText:
                '${(batteryPercent * 100).clamp(0, 100).toStringAsFixed(0)}%',
            percent: batteryPercent,
            barColor: const Color(0xFF10B981),
            isLight: isLight,
          ),
        ),
        if (asCard)
          Container(
            width: 1.0,
            height: 32,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            color: isLight
                ? const Color(0xFFE2E8F0)
                : Colors.white.withValues(alpha: 0.08),
          )
        else
          const SizedBox(width: 12),
        Expanded(
          child: _StatBar(
            icon: LucideIcons.gauge,
            label: 'Range',
            valueText: remainKmText,
            percent: distPercent,
            barColor:
                isLight ? const Color(0xFF2563EB) : const Color(0xFF60A5FA),
            isLight: isLight,
          ),
        ),
      ],
    );

    Widget content = statRow;

    if (asCard) {
      content = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
        child: statRow,
      );
    }

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: content,
    );
  }
}

class _StatBar extends StatelessWidget {
  final IconData icon;
  final String label;
  final String valueText;
  final double percent;
  final Color barColor;
  final bool isLight;

  const _StatBar({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.percent,
    required this.barColor,
    required this.isLight,
  });

  @override
  Widget build(BuildContext context) {
    final iconClr =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final labelClr =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final valueClr =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final trackClr = isLight
        ? const Color(0xFFF1F5F9)
        : Colors.white.withValues(alpha: 0.08);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: iconClr),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  color: labelClr,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: valueClr,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                Container(height: 4, width: c.maxWidth, color: trackClr),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                  height: 4,
                  width: c.maxWidth * percent.clamp(0.0, 1.0),
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
