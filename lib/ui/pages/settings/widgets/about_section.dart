import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// About Section for Settings Page
class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    final cardBg = isLight ? Colors.white : const Color(0xFF141922);
    final cardBorder = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final textPrimary = isLight
        ? const Color(0xFF0F172A)
        : const Color(0xFFF1F5F9);
    final textSecondary = isLight
        ? const Color(0xFF64748B)
        : const Color(0xFF94A3B8);
    final dividerClr = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final chipBg = isLight
        ? const Color(0xFFF8FAFC)
        : Colors.white.withValues(alpha: 0.04);
    final chipBorder = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder, width: 1),
        boxShadow: isLight
            ? const [
                BoxShadow(
                  color: Color(0x080F172A),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Icon(LucideIcons.info, size: 16, color: textSecondary),
              const SizedBox(width: 8),
              Text(
                'About',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // App Info
          _buildInfoRow(
            'Application',
            'MEVI Dashboard',
            textPrimary,
            textSecondary,
          ),
          _buildInfoRow('Version', '2.0.0', textPrimary, textSecondary),
          _buildInfoRow(
            'Platform',
            'Flutter Linux',
            textPrimary,
            textSecondary,
          ),

          const SizedBox(height: 12),
          Divider(color: dividerClr, height: 1),
          const SizedBox(height: 12),

          // Hardware Info
          _buildSubsectionTitle('Connected hardware', textSecondary),
          const SizedBox(height: 8),
          _buildHardwareGrid(textPrimary, textSecondary, chipBg, chipBorder),

          const SizedBox(height: 12),
          Divider(color: dividerClr, height: 1),
          const SizedBox(height: 12),

          // Credits
          _buildSubsectionTitle('Development', textSecondary),
          const SizedBox(height: 8),
          Text(
            'MEVI Autonomous Vehicle Project • Dashboard for monitoring and control',
            style: TextStyle(fontSize: 12, color: textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildHardwareGrid(
    Color textPrimary,
    Color textSecondary,
    Color chipBg,
    Color chipBorder,
  ) {
    final items = [
      ('Jetson AGX Xavier', LucideIcons.cpu),
      ('ZED Camera', LucideIcons.camera),
      ('Hokuyo LiDAR', LucideIcons.radar),
      ('Emlid RTK GPS', LucideIcons.navigation),
      ('Witmotion IMU', LucideIcons.gauge),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map(
            (item) => _buildHardwareChip(
              item.$1,
              item.$2,
              textPrimary,
              textSecondary,
              chipBg,
              chipBorder,
            ),
          )
          .toList(),
    );
  }

  Widget _buildHardwareChip(
    String name,
    IconData icon,
    Color textPrimary,
    Color textSecondary,
    Color chipBg,
    Color chipBorder,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: chipBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: chipBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textSecondary),
          const SizedBox(width: 6),
          Text(
            name,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: textSecondary)),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubsectionTitle(String title, Color textSecondary) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: textSecondary,
      ),
    );
  }
}
