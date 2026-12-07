import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dashboardmevi/ui/pages/navigation/bloc/navigation_cubit.dart';
import 'package:dashboardmevi/services/ros_service.dart';

class HeadingHUD extends StatelessWidget {
  final double? headingOverride;
  const HeadingHUD({super.key, this.headingOverride});

  String _headingToCardinal(double heading) {
    const dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
    final idx = ((heading % 360) / 45).round() % 8;
    return dirs[idx];
  }

  @override
  Widget build(BuildContext context) {
    context.read<NavigationCubit>().ensureSensorsHooked();

    final isLight = Theme.of(context).brightness == Brightness.light;

    final bgColor = isLight ? Colors.white : const Color(0xFF141922);
    final borderColor = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final textPrimary = isLight
        ? const Color(0xFF0F172A)
        : const Color(0xFFF1F5F9);
    final textSecondary = isLight
        ? const Color(0xFF64748B)
        : const Color(0xFF94A3B8);
    final iconColor = isLight
        ? const Color(0xFF2563EB)
        : const Color(0xFF60A5FA);

    final data = MediaQuery.of(context);
    final screenWidth = data.size.width;
    final screenHeight = data.size.height;

    final diagonal =
        math.sqrt(screenWidth * screenWidth + screenHeight * screenHeight) /
        data.devicePixelRatio;

    final isLaptop = diagonal >= 700;
    final isTablet = diagonal >= 500 && diagonal < 700;

    final double rightPos = isLaptop ? 40.0 : (isTablet ? 30.0 : 20.0);
    final double topPos = isLaptop ? 96.0 : (isTablet ? 80.0 : 72.0);
    final double iconSize = isLaptop ? 20.0 : (isTablet ? 18.0 : 16.0);
    final double horizontalPadding = isLaptop ? 12.0 : (isTablet ? 10.0 : 8.0);
    final double verticalPadding = isLaptop ? 8.0 : (isTablet ? 8.0 : 6.0);
    final double containerWidth = isLaptop ? 100.0 : (isTablet ? 88.0 : 76.0);
    final double fontSizeHeading = isLaptop ? 16.0 : (isTablet ? 14.0 : 12.0);
    final double fontSizeCardinal = isLaptop ? 11.0 : (isTablet ? 10.0 : 10.0);
    final double spacing = 8.0;
    const double borderRadiusValue = 12.0;

    return Positioned(
      right: rightPos,
      top: topPos,
      child: StreamBuilder<Map<String, double>>(
        stream: RosService().imuStream,
        builder: (context, snapshot) {
          double heading = headingOverride ??
              context.select(
                (NavigationCubit c) => c.state.fallbackHeadingDeg,
              );
          final imu = snapshot.data;
          // Hanya gunakan raw IMU yaw jika tidak ada headingOverride dan fallbackHeadingDeg belum terset (0.0)
          if (headingOverride == null && heading == 0.0 && imu != null && imu['yaw'] != null) {
            heading = imu['yaw']!;
          }

          return Container(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            constraints: BoxConstraints(
              minWidth: containerWidth,
            ),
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: heading * (math.pi / 180),
                  child: Icon(
                    Icons.navigation,
                    size: iconSize,
                    color: iconColor,
                  ),
                ),
                SizedBox(width: spacing),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${heading.toStringAsFixed(0)}°',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                        fontSize: fontSizeHeading,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      _headingToCardinal(heading),
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: fontSizeCardinal,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
