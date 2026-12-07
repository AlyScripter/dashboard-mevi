import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Row/column of 3 status toggle tiles (Lights / Power / Hazard).
class StatusIndicatorPanel extends StatefulWidget {
  final bool indicatorLampOn;
  final bool engineOn;
  final bool hazardOn;
  final Function(bool) onLampToggle;
  final Function(bool) onEngineToggle;
  final Function(bool) onHazardToggle;

  /// Layout direction for the 3 tiles. Defaults to [Axis.horizontal].
  final Axis direction;

  const StatusIndicatorPanel({
    super.key,
    required this.indicatorLampOn,
    required this.engineOn,
    required this.hazardOn,
    required this.onLampToggle,
    required this.onEngineToggle,
    required this.onHazardToggle,
    this.direction = Axis.horizontal,
  });

  @override
  State<StatusIndicatorPanel> createState() => _StatusIndicatorPanelState();
}

class _StatusIndicatorPanelState extends State<StatusIndicatorPanel> {
  Widget _buildStatusTile({
    required BuildContext context,
    required IconData icon,
    required String label,
    required bool active,
    required bool isAlert,
    required VoidCallback onTap,
  }) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    final inactiveBg = isLight ? Colors.white : const Color(0xFF141922);
    final inactiveBorder = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);

    final activeBg = isAlert
        ? const Color(0xFFDC2626)
        : (isLight ? const Color(0xFF2563EB) : const Color(0xFF1D4ED8));

    final contentClr = active
        ? Colors.white
        : (isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8));

    final shadows = (!active && isLight)
        ? const [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ]
        : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: 64,
          height: 64,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: active ? activeBg : inactiveBg,
            border: active ? null : Border.all(color: inactiveBorder, width: 1),
            boxShadow: shadows,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: contentClr),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: contentClr,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _buildStatusTile(
        context: context,
        icon: LucideIcons.lightbulb,
        label: 'Lights',
        active: widget.indicatorLampOn,
        isAlert: false,
        onTap: () => widget.onLampToggle(!widget.indicatorLampOn),
      ),
      _buildStatusTile(
        context: context,
        icon: LucideIcons.zap,
        label: 'Power',
        active: widget.engineOn,
        isAlert: false,
        onTap: () => widget.onEngineToggle(!widget.engineOn),
      ),
      _buildStatusTile(
        context: context,
        icon: LucideIcons.triangleAlert,
        label: 'Hazard',
        active: widget.hazardOn,
        isAlert: true,
        onTap: () => widget.onHazardToggle(!widget.hazardOn),
      ),
    ];

    if (widget.direction == Axis.vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            tiles[i],
          ],
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          tiles[i],
        ],
      ],
    );
  }
}
