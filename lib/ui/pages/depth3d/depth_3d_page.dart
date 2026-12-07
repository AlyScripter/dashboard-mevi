import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:dashboardmevi/ui/pages/depth3d/widgets/depth_3d_point_cloud_view.dart';

/// Depth 3D Page — RGB-D camera point cloud + 3D bounding boxes.
///
/// Matches the quiet instrumental page shell of Data & LiDAR 3D BEV
/// without the bottom-left destination card so the 3D viewport stays clear.
class Depth3dPage extends StatelessWidget {
  const Depth3dPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    final pageBg = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0C0F14);
    final cardBg = isLight ? Colors.white : const Color(0xFF141922);
    final cardBorder = isLight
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
    final textPrimary =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final textSecondary =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        color: pageBg,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Bar: quiet instrumental header card matching Data & LiDAR pages
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cardBorder, width: 1.0),
                      boxShadow: cardShadows,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.box,
                          size: 16,
                          color: isLight
                              ? const Color(0xFF2563EB)
                              : const Color(0xFF60A5FA),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Depth 3D',
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.2,
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'RGB-D Point Cloud & 3D Fusion',
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.2,
                                fontWeight: FontWeight.w400,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Full Depth 3D Viewport Frame (nested radius 12 -> 8 with 4px padding)
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cardBorder, width: 1.0),
                  boxShadow: cardShadows,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const Depth3dPointCloudView(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
