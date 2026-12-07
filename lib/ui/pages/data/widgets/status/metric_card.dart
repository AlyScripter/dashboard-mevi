import 'package:flutter/material.dart';
import '../../models/metric_model.dart';

class MetricCard extends StatelessWidget {
  final MetricData metric;
  final bool hovered;

  const MetricCard({super.key, required this.metric, this.hovered = false});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    final cardColor = isLight ? Colors.white : const Color(0xFF141922);
    final cardBorderColor = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final cardShadows = isLight
        ? const [
            BoxShadow(
              color: Color(0x080F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ]
        : null;

    final iconClr =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final labelClr =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final valueClr =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final unitClr =
        isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorderColor, width: 1.0),
        boxShadow: cardShadows,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(metric.icon, color: iconClr, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  metric.label,
                  style: TextStyle(
                    color: labelClr,
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                metric.value,
                style: TextStyle(
                  color: valueClr,
                  fontSize: 22,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              Text(
                metric.unit,
                style: TextStyle(
                  color: unitClr,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
