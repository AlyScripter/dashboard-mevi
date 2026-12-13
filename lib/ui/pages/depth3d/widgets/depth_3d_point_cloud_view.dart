import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:dashboardmevi/model/cam_cloud_frame.dart';
import 'package:dashboardmevi/services/ros_service.dart';
import 'package:dashboardmevi/ui/core/widgets/sensors/car_3d_viewer_widget.dart';

/// Color modes for `/bev/camcloud` rendering.
enum Depth3dColorMode {
  rgbObject('RGB'),
  semantic('Semantic'),
  height('Height');

  final String label;
  const Depth3dColorMode(this.label);
}

@immutable
class _Depth3dLayers {
  final bool showCamCloud;
  final bool showBoxes;
  final bool showWaypoints;

  const _Depth3dLayers({
    this.showCamCloud = true,
    this.showBoxes = true,
    this.showWaypoints = false,
  });

  _Depth3dLayers copyWith({
    bool? showCamCloud,
    bool? showBoxes,
    bool? showWaypoints,
  }) {
    return _Depth3dLayers(
      showCamCloud: showCamCloud ?? this.showCamCloud,
      showBoxes: showBoxes ?? this.showBoxes,
      showWaypoints: showWaypoints ?? this.showWaypoints,
    );
  }
}

/// Camera POV presets for Depth 3D viewer.
enum Depth3dPovMode {
  bev('BEV'),
  perspective3d('3D');

  final String label;
  const Depth3dPovMode(this.label);
}

@immutable
class _OrbitCam {
  final double azimuth;
  final double elevation;
  final double distance;
  final double targetX;
  final double targetZ;

  /// Elevated Bird's-Eye View (~70° pitch) with ego reference at bottom and
  /// minimal forward radial distortion.
  static const _OrbitCam bev = _OrbitCam(
    azimuth: math.pi,
    elevation: 1.22,
    distance: 17.2,
    targetX: 7.4,
    targetZ: 0.0,
  );

  /// Closer low-angle 3D perspective positioned near the vehicle hood so the
  /// depth point cloud fills the frame cleanly with minimal bottom margin.
  static const _OrbitCam perspective3d = _OrbitCam(
    azimuth: math.pi,
    elevation: 0.23,
    distance: 7.6,
    targetX: 8.6,
    targetZ: 0.45,
  );

  const _OrbitCam({
    this.azimuth = math.pi,
    this.elevation = 1.22,
    this.distance = 18.0,
    this.targetX = 6.5,
    this.targetZ = 0.0,
  });

  _OrbitCam copyWith({
    double? azimuth,
    double? elevation,
    double? distance,
    double? targetX,
    double? targetZ,
  }) {
    return _OrbitCam(
      azimuth: azimuth ?? this.azimuth,
      elevation: elevation ?? this.elevation,
      distance: distance ?? this.distance,
      targetX: targetX ?? this.targetX,
      targetZ: targetZ ?? this.targetZ,
    );
  }
}

class _Box3d {
  final int? id;
  final String cls;
  final bool isDepthOnly;
  final double cx, cy, cz, l, w, h, yaw;
  const _Box3d({
    this.id,
    this.cls = 'Object',
    this.isDepthOnly = false,
    required this.cx,
    required this.cy,
    required this.cz,
    required this.l,
    required this.w,
    required this.h,
    required this.yaw,
  });
}

class _BevFrameOverlayData {
  final int? frameIdx;
  final List<_Box3d> boxes;
  final Float32List waypoints;

  const _BevFrameOverlayData({
    required this.frameIdx,
    required this.boxes,
    required this.waypoints,
  });
}

/// Interactive 3D viewer fusing `/bev/camcloud` (RGB-D segmented point cloud),
/// `/bev/frame` (green 3D bounding boxes + waypoints), and `/bev/class_color_map`
/// in a unified LiDAR coordinate frame.
class Depth3dPointCloudView extends StatefulWidget {
  const Depth3dPointCloudView({super.key});

  @override
  State<Depth3dPointCloudView> createState() => _Depth3dPointCloudViewState();
}

/// Default per-class box styles matching `fase10_stream.py` (`/bev/object_style`).
/// Used as fallback when Flutter connects after the one-shot `/bev/object_style`
/// message was already published at stream startup; overridden immediately if
/// `/bev/object_style` arrives from ROS.
const Map<String, BevObjectStyle> _defaultObjectStyles = {
  'Car': BevObjectStyle(label: 'Mobil', color: Color(0xFF7B2CBF), clsId: 4),
  'Person': BevObjectStyle(label: 'Orang', color: Color(0xFFE00000), clsId: 5),
  'Motorcycle': BevObjectStyle(
    label: 'Motor',
    color: Color(0xFF1E88E5),
    clsId: 4,
  ),
  'Bicycle': BevObjectStyle(
    label: 'Sepeda',
    color: Color(0xFF00ACC1),
    clsId: 4,
  ),
};

class _Depth3dPointCloudViewState extends State<Depth3dPointCloudView> {
  StreamSubscription<CamCloudFrame>? _camCloudSub;
  StreamSubscription<Map<String, dynamic>>? _bevFrameSub;
  StreamSubscription<Map<int, Color>>? _classColorSub;
  StreamSubscription<Map<String, BevObjectStyle>>? _objectStyleSub;
  StreamSubscription<bool>? _connectionSub;
  Timer? _staleTimer;

  static const Duration _streamTimeout = Duration(seconds: 3);

  final ValueNotifier<CamCloudFrame?> _camCloud = ValueNotifier(null);
  final ValueNotifier<_BevFrameOverlayData?> _bevOverlay = ValueNotifier(null);
  final ValueNotifier<_OrbitCam> _cam = ValueNotifier(_OrbitCam.bev);
  final ValueNotifier<Depth3dPovMode> _povMode = ValueNotifier(
    Depth3dPovMode.bev,
  );
  final ValueNotifier<Depth3dColorMode> _colorMode = ValueNotifier(
    Depth3dColorMode.rgbObject,
  );
  final ValueNotifier<_Depth3dLayers> _layers = ValueNotifier(
    const _Depth3dLayers(),
  );
  final ValueNotifier<Map<int, Color>> _classColors = ValueNotifier(const {});
  final ValueNotifier<Map<String, BevObjectStyle>> _objectStyles = ValueNotifier(
    _defaultObjectStyles,
  );

  final _Depth3dScratch _scratch = _Depth3dScratch();
  double _pinchStartDist = 18.0;

  // Ego 3D car snapshot (same lightweight WebView->PNG pattern as LiDAR 3D BEV)
  static const double _egoWebViewPx = 220.0;
  static const double _egoLengthMeters = 3.8;
  ui.Image? _egoImage;
  late final Listenable _egoListenable = Listenable.merge([
    _cam,
    _povMode,
    _camCloud,
    _bevOverlay,
  ]);

  @override
  void initState() {
    super.initState();
    final ros = RosService();

    // Only keep static palette/style metadata cached (sent once at stream start).
    // Do NOT load stale point-cloud/frame cache so re-entering this page after
    // stream stops or disconnects always starts clean (WAITING).
    _classColors.value = ros.bevClassColorMap ?? const {};
    _objectStyles.value = ros.bevObjectStyle ?? _defaultObjectStyles;

    _camCloudSub = ros.bevCamCloudStream.listen((frame) {
      if (!mounted) return;
      _camCloud.value = frame;
      _resetStaleTimer();
    });
    _bevFrameSub = ros.bevFrameStream.listen((frame) {
      if (!mounted) return;
      final parsed = _parseBevOverlay(frame);
      if (parsed != null) {
        // Hold last _camCloud while stream is active and /bev/frame arrives faster.
        _bevOverlay.value = parsed;
        _resetStaleTimer();
      }
    });
    _classColorSub = ros.bevClassColorMapStream.listen((cmap) {
      if (mounted) _classColors.value = cmap;
    });
    _objectStyleSub = ros.bevObjectStyleStream.listen((styles) {
      if (mounted) _objectStyles.value = styles;
    });
    _connectionSub = ros.connectionStream.listen((connected) {
      if (!connected) _clearStreamData();
    });
  }

  void _resetStaleTimer() {
    _staleTimer?.cancel();
    _staleTimer = Timer(_streamTimeout, _clearStreamData);
  }

  void _clearStreamData() {
    _staleTimer?.cancel();
    _staleTimer = null;
    if (!mounted) return;
    if (_camCloud.value != null) _camCloud.value = null;
    if (_bevOverlay.value != null) _bevOverlay.value = null;
  }

  @override
  void dispose() {
    _staleTimer?.cancel();
    _camCloudSub?.cancel();
    _bevFrameSub?.cancel();
    _classColorSub?.cancel();
    _objectStyleSub?.cancel();
    _connectionSub?.cancel();
    _camCloud.dispose();
    _bevOverlay.dispose();
    _cam.dispose();
    _povMode.dispose();
    _colorMode.dispose();
    _layers.dispose();
    _classColors.dispose();
    _objectStyles.dispose();
    _egoImage?.dispose();
    super.dispose();
  }

  _BevFrameOverlayData? _parseBevOverlay(Map<String, dynamic> frame) {
    try {
      final raw = frame['raw'];
      if (raw is! Map) return null;

      // 3D Bounding boxes from /bev/frame obj.
      final boxes = <_Box3d>[];
      final objList = raw['obj'];
      if (objList is List) {
        for (final o in objList) {
          if (o is! Map) continue;
          boxes.add(
            _Box3d(
              id: (o['id'] as num?)?.toInt(),
              cls: (o['cls'] as String?) ?? 'Object',
              isDepthOnly: o['st'] == 'D',
              cx: (o['cx'] as num?)?.toDouble() ?? 0.0,
              cy: (o['cy'] as num?)?.toDouble() ?? 0.0,
              cz: (o['cz'] as num?)?.toDouble() ?? 0.0,
              l: (o['l'] as num?)?.toDouble() ?? 0.0,
              w: (o['w'] as num?)?.toDouble() ?? 0.0,
              h: (o['h'] as num?)?.toDouble() ?? 0.0,
              yaw: (o['yaw'] as num?)?.toDouble() ?? 0.0,
            ),
          );
        }
      }

      // Optional waypoints.
      Float32List wp = Float32List(0);
      final wpList = raw['wp'];
      if (wpList is List && wpList.isNotEmpty) {
        final tmp = Float32List(wpList.length * 2);
        int k = 0;
        for (final p in wpList) {
          if (p is List && p.length >= 2) {
            final x = p[0];
            final y = p[1];
            if (x is num && y is num) {
              tmp[k++] = x.toDouble();
              tmp[k++] = y.toDouble();
            }
          }
        }
        wp = k == tmp.length ? tmp : Float32List.sublistView(tmp, 0, k);
      }

      return _BevFrameOverlayData(
        frameIdx: (frame['frame_idx'] as num?)?.toInt(),
        boxes: boxes,
        waypoints: wp,
      );
    } catch (e) {
      debugPrint('Depth3dPointCloudView: failed to parse /bev/frame: $e');
      return null;
    }
  }

  Future<void> _onEgoSnapshot(Uint8List png) async {
    if (_egoImage != null) return;
    try {
      final codec = await ui.instantiateImageCodec(png);
      final fr = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        fr.image.dispose();
        return;
      }
      setState(() => _egoImage = fr.image);
    } catch (e) {
      debugPrint('Depth3dPointCloudView: ego snapshot decode failed: $e');
    }
  }

  Widget _buildEgoBody(bool isLight) {
    final img = _egoImage;

    final Widget car = img != null
        ? RawImage(
            image: img,
            width: _egoWebViewPx,
            height: _egoWebViewPx,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          )
        : Car3DViewerWidget(
            key: const ValueKey('depth3d-ego-car'),
            speed: 0,
            steeringAngle: 0,
            height: _egoWebViewPx,
            width: _egoWebViewPx,
            cameraOrbit: '0deg 20deg 105%',
            captureSnapshot: true,
            onSnapshot: _onEgoSnapshot,
          );

    Widget shadow = const SizedBox.shrink();
    if (isLight) {
      shadow = img != null
          ? Transform.translate(
              offset: const Offset(0, 3),
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Color(0x8C000000),
                    BlendMode.srcIn,
                  ),
                  child: RawImage(
                    image: img,
                    width: _egoWebViewPx,
                    height: _egoWebViewPx,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.low,
                  ),
                ),
              ),
            )
          : Center(
              child: Container(
                width: _egoWebViewPx * 0.42,
                height: _egoWebViewPx * 0.72,
                decoration: BoxDecoration(
                  color: const Color(0x22000000),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x59000000),
                      blurRadius: 18,
                      spreadRadius: 2,
                    ),
                  ],
                ),
              ),
            );
    }

    return SizedBox(
      width: _egoWebViewPx,
      height: _egoWebViewPx,
      child: Stack(alignment: Alignment.center, children: [shadow, car]),
    );
  }

  Widget _buildEgoOverlay(Size size, bool isLight) {
    return AnimatedBuilder(
      animation: _egoListenable,
      child: IgnorePointer(child: _buildEgoBody(isLight)),
      builder: (context, body) {
        final hasData = _camCloud.value != null || _bevOverlay.value != null;
        final isBev = _povMode.value == Depth3dPovMode.bev;
        if (!hasData || !isBev || size.isEmpty) {
          return const SizedBox.shrink();
        }

        final cs = _cam.value;
        final camera = _Camera3d(cs, size);
        // Position ego car forward so its front bumper meets the nearest ZED
        // depth-cloud edge (~3.2m) cleanly without altering world point/box coordinates.
        final c = camera.project(1.35, 0.0, 0.55);
        final r = camera.project(1.35, 1.0, 0.55);
        if (c == null || r == null) return const SizedBox.shrink();

        final pixelsPerMeter = (r - c).distance;
        final sizePx = (pixelsPerMeter * _egoLengthMeters).clamp(
          36.0,
          _egoWebViewPx,
        );
        final scale = sizePx / _egoWebViewPx;

        final k = math.sin(cs.elevation).abs().clamp(0.5, 1.0);
        final g = -cs.azimuth + math.pi;
        final angle = math.atan2(-math.sin(g), math.cos(g) * k);

        return Positioned(
          left: c.dx - _egoWebViewPx / 2,
          top: c.dy - _egoWebViewPx / 2,
          width: _egoWebViewPx,
          height: _egoWebViewPx,
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.center,
            child: Transform.rotate(angle: angle, child: body),
          ),
        );
      },
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      final dy = event.scrollDelta.dy;
      if (dy == 0) return;
      final factor = dy > 0 ? 1.12 : 0.89;
      final c = _cam.value;
      _cam.value = c.copyWith(
        distance: (c.distance * factor).clamp(4.0, 60.0),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    return Listener(
      onPointerSignal: _onPointerSignal,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (_) {
          _pinchStartDist = _cam.value.distance;
        },
        onScaleUpdate: (details) {
          final c = _cam.value;
          double nextDist = c.distance;
          if ((details.scale - 1.0).abs() > 0.01) {
            nextDist = (_pinchStartDist / details.scale).clamp(4.0, 60.0);
          }
          final dAz = -details.focalPointDelta.dx * 0.0065;
          final dEl = details.focalPointDelta.dy * 0.0065;
          _cam.value = c.copyWith(
            azimuth: c.azimuth + dAz,
            elevation: (c.elevation + dEl).clamp(0.08, 1.56),
            distance: nextDist,
          );
        },
        child: Container(
          color: isLight ? Colors.white : const Color(0xFF05070C),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              return Stack(
                fit: StackFit.expand,
                children: [
                  // Main 3D GPU-accelerated canvas
                  CustomPaint(
                    painter: _Depth3dPainter(
                      camCloud: _camCloud,
                      bevOverlay: _bevOverlay,
                      cam: _cam,
                      povMode: _povMode,
                      colorMode: _colorMode,
                      layers: _layers,
                      classColors: _classColors,
                      objectStyles: _objectStyles,
                      scratch: _scratch,
                      isLight: isLight,
                    ),
                  ),

                  // Top-down 3D MEVI ego car overlay in BEV mode
                  _buildEgoOverlay(size, isLight),

              // Empty-state prompt until any frame arrives
              ValueListenableBuilder<CamCloudFrame?>(
                valueListenable: _camCloud,
                builder: (context, cc, _) {
                  return ValueListenableBuilder<_BevFrameOverlayData?>(
                    valueListenable: _bevOverlay,
                    builder: (context, bev, _) {
                      if (cc != null || bev != null) {
                        return const SizedBox.shrink();
                      }
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.box,
                              size: 40,
                              color: isLight
                                  ? const Color(0xFF94A3B8)
                                  : Colors.white.withValues(alpha: 0.28),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Waiting for /bev/camcloud & /bev/frame',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: isLight
                                    ? const Color(0xFF475569)
                                    : const Color(0xFF94A3B8),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Drag to orbit · Scroll or pinch to zoom',
                              style: TextStyle(
                                fontSize: 11,
                                color: isLight
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),

              // Top-left: Live status + frame counters
              Positioned(
                top: 12,
                left: 12,
                child: _buildStatusPill(isLight),
              ),

              // Top-right: Color mode selector + layer toggles
              Positioned(
                top: 12,
                right: 12,
                child: _buildControlPanel(isLight),
              ),

                  // Bottom-right: Quick BEV | 3D POV toggle + Reset POV button
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildPovToggle(isLight),
                        const SizedBox(width: 8),
                        _buildResetPovButton(isLight),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill(bool isLight) {
    final panelBg = isLight ? Colors.white : const Color(0xFF141922);
    final panelBorder = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final panelShadows = isLight
        ? const [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ]
        : null;

    return ValueListenableBuilder<CamCloudFrame?>(
      valueListenable: _camCloud,
      builder: (context, cc, _) {
        return ValueListenableBuilder<_BevFrameOverlayData?>(
          valueListenable: _bevOverlay,
          builder: (context, bev, _) {
            final isLive = cc != null || bev != null;
            final dotColor =
                isLive ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
            final liveTextColor = isLive
                ? (isLight ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9))
                : (isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8));
            final idx = cc?.idx ?? bev?.frameIdx;
            final camPts = cc?.count ?? 0;
            final boxCount = bev?.boxes.length ?? 0;

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: panelBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: panelBorder, width: 1.0),
                boxShadow: panelShadows,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isLive ? 'Live' : 'Waiting',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: liveTextColor,
                    ),
                  ),
                  if (idx != null) ...[
                    _pillDivider(isLight),
                    Text(
                      '#$idx',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isLight
                            ? const Color(0xFF0F172A)
                            : const Color(0xFFF1F5F9),
                      ),
                    ),
                  ],
                  _pillDivider(isLight),
                  Text(
                    'Cam $camPts · Box $boxCount',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isLight
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _pillDivider(bool isLight) => Container(
        width: 1,
        height: 14,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        color: isLight
            ? const Color(0xFFE2E8F0)
            : Colors.white.withValues(alpha: 0.08),
      );

  Widget _buildControlPanel(bool isLight) {
    final panelBg = isLight ? Colors.white : const Color(0xFF141922);
    final panelBorder = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final panelShadows = isLight
        ? const [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ]
        : null;

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: panelBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: panelBorder, width: 1.0),
        boxShadow: panelShadows,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 3 color modes: RGB, Semantic, Height
          ValueListenableBuilder<Depth3dColorMode>(
            valueListenable: _colorMode,
            builder: (context, mode, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: Depth3dColorMode.values.map((m) {
                  final selected = mode == m;
                  return Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: GestureDetector(
                      onTap: () => _colorMode.value = m,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? (isLight
                                  ? const Color(0xFF2563EB)
                                  : const Color(0xFFF1F5F9))
                              : (isLight
                                  ? const Color(0xFFF8FAFC)
                                  : Colors.white.withValues(alpha: 0.05)),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: selected
                                ? Colors.transparent
                                : (isLight
                                    ? const Color(0xFFE2E8F0)
                                    : Colors.white.withValues(alpha: 0.08)),
                          ),
                        ),
                        child: Text(
                          m.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: selected
                                ? (isLight
                                    ? Colors.white
                                    : const Color(0xFF0C0F14))
                                : (isLight
                                    ? const Color(0xFF475569)
                                    : const Color(0xFF94A3B8)),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 6),
          // Layer visibility chips (CamCloud, Box 3D, WP)
          ValueListenableBuilder<_Depth3dLayers>(
            valueListenable: _layers,
            builder: (context, l, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _layerChip(
                    'CamCloud',
                    l.showCamCloud,
                    const Color(0xFFFF4D6D),
                    isLight,
                    () => _layers.value =
                        l.copyWith(showCamCloud: !l.showCamCloud),
                  ),
                  _layerChip(
                    'Box 3D',
                    l.showBoxes,
                    isLight
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF00FF41),
                    isLight,
                    () => _layers.value = l.copyWith(showBoxes: !l.showBoxes),
                  ),
                  _layerChip(
                    'WP',
                    l.showWaypoints,
                    const Color(0xFF00B0FF),
                    isLight,
                    () => _layers.value =
                        l.copyWith(showWaypoints: !l.showWaypoints),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _layerChip(
    String label,
    bool active,
    Color dotColor,
    bool isLight,
    VoidCallback onTap,
  ) {
    final activeBg = isLight
        ? const Color(0xFFF8FAFC)
        : Colors.white.withValues(alpha: 0.08);
    final activeBorder = isLight
        ? const Color(0xFFCBD5E1)
        : Colors.white.withValues(alpha: 0.16);
    final inactiveBorder = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.06);
    final activeText =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final inactiveText =
        isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final inactiveDot =
        isLight ? const Color(0xFFCBD5E1) : Colors.white.withValues(alpha: 0.2);

    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: active ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: active ? activeBorder : inactiveBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? dotColor : inactiveDot,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: active ? activeText : inactiveText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectPovMode(Depth3dPovMode mode) {
    _povMode.value = mode;
    _cam.value =
        mode == Depth3dPovMode.bev ? _OrbitCam.bev : _OrbitCam.perspective3d;
  }

  Widget _buildPovToggle(bool isLight) {
    final panelBg = isLight ? Colors.white : const Color(0xFF141922);
    final panelBorder = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final panelShadows = isLight
        ? const [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ]
        : null;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: panelBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: panelBorder),
        boxShadow: panelShadows,
      ),
      child: ValueListenableBuilder<Depth3dPovMode>(
        valueListenable: _povMode,
        builder: (context, currentMode, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: Depth3dPovMode.values.map((mode) {
              final active = mode == currentMode;
              return GestureDetector(
                onTap: () => _selectPovMode(mode),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFF2563EB)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    mode.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active
                          ? Colors.white
                          : (isLight
                              ? const Color(0xFF64748B)
                              : const Color(0xFF94A3B8)),
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Widget _buildResetPovButton(bool isLight) {
    return Tooltip(
      message: 'Reset Camera POV',
      child: GestureDetector(
        onTap: () => _selectPovMode(_povMode.value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isLight ? Colors.white : const Color(0xFF141922),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isLight
                  ? const Color(0xFFE2E8F0)
                  : Colors.white.withValues(alpha: 0.08),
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
              Icon(
                LucideIcons.focus,
                size: 16,
                color: isLight
                    ? const Color(0xFF2563EB)
                    : const Color(0xFF60A5FA),
              ),
              const SizedBox(width: 8),
              Text(
                'Reset POV',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isLight
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF1F5F9),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reusable scratch buffers to avoid allocations during 3D rendering.
class _Depth3dScratch {
  Float32List secondary2d = Float32List(8192);
  Float32List triPositions = Float32List(32768);
  Int32List triColors = Int32List(16384);
  Float32List semOther = Float32List(8192);
  Float32List semRoad = Float32List(8192);
  Float32List semObj = Float32List(8192);
  final Float64List boxCorners = Float64List(16);

  Float32List ensureSecondary2d(int floatsNeeded) {
    if (secondary2d.length < floatsNeeded) {
      secondary2d = Float32List(floatsNeeded + (floatsNeeded >> 2));
    }
    return secondary2d;
  }

  void ensureTriangles(int pointCount) {
    final posLen = pointCount * 6;
    final colLen = pointCount * 3;
    if (triPositions.length < posLen) {
      triPositions = Float32List(posLen + (posLen >> 2));
    }
    if (triColors.length < colLen) {
      triColors = Int32List(colLen + (colLen >> 2));
    }
  }

  void ensureSemantic(int maxPoints) {
    final need = maxPoints * 2;
    if (semOther.length < need) semOther = Float32List(need);
    if (semRoad.length < need) semRoad = Float32List(need);
    if (semObj.length < need) semObj = Float32List(need);
  }
}

class _Camera3d {
  final double px, py, pz;
  final double rx, ry, rz;
  final double ux, uy, uz;
  final double fx, fy, fz;
  final double f;
  final double cx, cy;
  final double minX, maxX, minY, maxY;

  static const double _fovYRad = 0.92;
  static const double _near = 0.35;

  factory _Camera3d(_OrbitCam cs, Size size) {
    final cosE = math.cos(cs.elevation);
    final sinE = math.sin(cs.elevation);
    final cosA = math.cos(cs.azimuth);
    final sinA = math.sin(cs.azimuth);

    final px = cs.targetX + cs.distance * cosE * cosA;
    final py = cs.distance * cosE * sinA;
    final pz = cs.targetZ + cs.distance * sinE;

    var fx = cs.targetX - px;
    var fy = -py;
    var fz = cs.targetZ - pz;
    final fLen = math.sqrt(fx * fx + fy * fy + fz * fz);
    if (fLen > 1e-9) {
      fx /= fLen;
      fy /= fLen;
      fz /= fLen;
    }

    // World up = (0, 0, 1); right = forward x worldUp = (fy, -fx, 0)
    var rx = fy;
    var ry = -fx;
    const rz = 0.0;
    final rLen = math.sqrt(rx * rx + ry * ry);
    if (rLen < 1e-6) {
      rx = 1.0;
      ry = 0.0;
    } else {
      rx /= rLen;
      ry /= rLen;
    }

    // up = right x forward
    final ux = ry * fz - rz * fy;
    final uy = rz * fx - rx * fz;
    final uz = rx * fy - ry * fx;

    final f = (size.height / 2.0) / math.tan(_fovYRad / 2.0);
    return _Camera3d._(
      px: px,
      py: py,
      pz: pz,
      rx: rx,
      ry: ry,
      rz: rz,
      ux: ux,
      uy: uy,
      uz: uz,
      fx: fx,
      fy: fy,
      fz: fz,
      f: f,
      cx: size.width / 2.0,
      cy: size.height / 2.0,
      minX: -20.0,
      maxX: size.width + 20.0,
      minY: -20.0,
      maxY: size.height + 20.0,
    );
  }

  const _Camera3d._({
    required this.px,
    required this.py,
    required this.pz,
    required this.rx,
    required this.ry,
    required this.rz,
    required this.ux,
    required this.uy,
    required this.uz,
    required this.fx,
    required this.fy,
    required this.fz,
    required this.f,
    required this.cx,
    required this.cy,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  Offset? project(double x, double y, double z) {
    final dx = x - px;
    final dy = y - py;
    final dz = z - pz;
    final vz = dx * fx + dy * fy + dz * fz;
    if (vz <= _near) return null;
    final k = f / vz;
    return Offset(
      cx + (dx * rx + dy * ry + dz * rz) * k,
      cy - (dx * ux + dy * uy + dz * uz) * k,
    );
  }
}

class _Depth3dPainter extends CustomPainter {
  final ValueListenable<CamCloudFrame?> camCloud;
  final ValueListenable<_BevFrameOverlayData?> bevOverlay;
  final ValueListenable<_OrbitCam> cam;
  final ValueListenable<Depth3dPovMode> povMode;
  final ValueListenable<Depth3dColorMode> colorMode;
  final ValueListenable<_Depth3dLayers> layers;
  final ValueListenable<Map<int, Color>> classColors;
  final ValueListenable<Map<String, BevObjectStyle>> objectStyles;
  final _Depth3dScratch scratch;
  final bool isLight;

  _Depth3dPainter({
    required this.camCloud,
    required this.bevOverlay,
    required this.cam,
    required this.povMode,
    required this.colorMode,
    required this.layers,
    required this.classColors,
    required this.objectStyles,
    required this.scratch,
    required this.isLight,
  }) : super(
          repaint: Listenable.merge([
            camCloud,
            bevOverlay,
            cam,
            povMode,
            colorMode,
            layers,
            classColors,
            objectStyles,
          ]),
        );

  static const Color _objectRedColor = Color(0xFFFF1744);
  static const Color _roadBlueColor = Color(0xFF2979FF);
  static const Color _otherGrayColor = Color(0xFF94A3B8);
  static const Color _boxGreenDark = Color(0xFF00FF41);
  static const Color _boxGreenLight = Color(0xFF16A34A);

  final Paint _vertexPaint = Paint();

  final Paint _semPointPaint = Paint()
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round;

  final Paint _objRedPaint = Paint()
    ..color = _objectRedColor
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round;

  final Paint _boxPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..strokeJoin = StrokeJoin.round;

  final Paint _axisPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;

  static const List<List<int>> _boxEdges = [
    [0, 1],
    [1, 2],
    [2, 3],
    [3, 0],
    [4, 5],
    [5, 6],
    [6, 7],
    [7, 4],
    [0, 4],
    [1, 5],
    [2, 6],
    [3, 7],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final camera = _Camera3d(cam.value, size);
    final lyr = layers.value;
    final mode = colorMode.value;
    final bev = bevOverlay.value;
    final cc = camCloud.value;
    final isBev = povMode.value == Depth3dPovMode.bev;

    // 1. Camera RGB-D point cloud from /bev/camcloud
    if (lyr.showCamCloud && cc != null && cc.count > 0) {
      _drawCamCloud(canvas, camera, cc, mode);
    }

    // 2. Optional waypoints from /bev/frame wp (BEV cyan ribbon style)
    if (lyr.showWaypoints && bev != null && bev.waypoints.length >= 4) {
      _drawWaypoints(canvas, size, camera, bev.waypoints);
    }

    // 3. Colored 3D wireframe bounding boxes + class labels from /bev/frame obj
    if (lyr.showBoxes && bev != null && bev.boxes.isNotEmpty) {
      _drawWireframeBoxes(canvas, camera, bev.boxes);
    }

    // 4. Ego RGB XYZ axes in 3D mode (BEV mode renders the 3D MEVI car overlay)
    if (!isBev && (cc != null || bev != null)) {
      _drawEgoAxes(canvas, camera);
    }
  }

  void _drawCamCloud(
    Canvas canvas,
    _Camera3d camera,
    CamCloudFrame cc,
    Depth3dColorMode mode,
  ) {
    final n = cc.count;
    final xyz = cc.xyz;
    final clsArr = cc.classes;

    if (mode == Depth3dColorMode.semantic) {
      scratch.ensureSemantic(n);
      final otherBuf = scratch.semOther;
      final roadBuf = scratch.semRoad;
      final objBuf = scratch.semObj;
      int wOther = 0;
      int wRoad = 0;
      int wObj = 0;

      for (int i = 0, j = 0; i < n; i++, j += 3) {
        final dx = xyz[j] - camera.px;
        final dy = xyz[j + 1] - camera.py;
        final dz = xyz[j + 2] - camera.pz;
        final vz = dx * camera.fx + dy * camera.fy + dz * camera.fz;
        if (vz <= _Camera3d._near) continue;
        final k = camera.f / vz;
        final sx =
            camera.cx + (dx * camera.rx + dy * camera.ry + dz * camera.rz) * k;
        final sy =
            camera.cy - (dx * camera.ux + dy * camera.uy + dz * camera.uz) * k;
        if (sx < camera.minX ||
            sx > camera.maxX ||
            sy < camera.minY ||
            sy > camera.maxY) {
          continue;
        }
        final c = clsArr[i];
        if (c == 4 || c == 5) {
          objBuf[wObj++] = sx;
          objBuf[wObj++] = sy;
        } else if (c == 1) {
          roadBuf[wRoad++] = sx;
          roadBuf[wRoad++] = sy;
        } else {
          otherBuf[wOther++] = sx;
          otherBuf[wOther++] = sy;
        }
      }

      if (wOther > 0) {
        _semPointPaint.color = classColors.value[0] ?? _otherGrayColor;
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.sublistView(otherBuf, 0, wOther),
          _semPointPaint,
        );
      }
      if (wRoad > 0) {
        _semPointPaint.color = _roadBlueColor;
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.sublistView(roadBuf, 0, wRoad),
          _semPointPaint,
        );
      }
      if (wObj > 0) {
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.sublistView(objBuf, 0, wObj),
          _objRedPaint,
        );
      }
      return;
    }

    // RGB + Object Red or Height heatmap using 1 GPU drawVertices call
    scratch.ensureTriangles(n);
    final pos = scratch.triPositions;
    final col = scratch.triColors;
    final redBuf = mode == Depth3dColorMode.rgbObject
        ? scratch.ensureSecondary2d(n * 2)
        : null;

    int triVerts = 0;
    int posW = 0;
    int colW = 0;
    int redW = 0;
    const double h = 1.55;
    final rgbArr = cc.rgbArgb;

    for (int i = 0, j = 0; i < n; i++, j += 3) {
      final x = xyz[j];
      final y = xyz[j + 1];
      final z = xyz[j + 2];

      final dx = x - camera.px;
      final dy = y - camera.py;
      final dz = z - camera.pz;
      final vz = dx * camera.fx + dy * camera.fy + dz * camera.fz;
      if (vz <= _Camera3d._near) continue;
      final k = camera.f / vz;
      final sx =
          camera.cx + (dx * camera.rx + dy * camera.ry + dz * camera.rz) * k;
      final sy =
          camera.cy - (dx * camera.ux + dy * camera.uy + dz * camera.uz) * k;
      if (sx < camera.minX ||
          sx > camera.maxX ||
          sy < camera.minY ||
          sy > camera.maxY) {
        continue;
      }

      if (mode == Depth3dColorMode.rgbObject) {
        final cls = clsArr[i];
        if (cls == 4 || cls == 5) {
          redBuf![redW++] = sx;
          redBuf[redW++] = sy;
          continue;
        }
        final argb = rgbArr[i];
        pos[posW++] = sx;
        pos[posW++] = sy - h;
        pos[posW++] = sx - h;
        pos[posW++] = sy + h;
        pos[posW++] = sx + h;
        pos[posW++] = sy + h;
        col[colW++] = argb;
        col[colW++] = argb;
        col[colW++] = argb;
        triVerts += 3;
      } else {
        final argb = _heightArgb(z);
        pos[posW++] = sx;
        pos[posW++] = sy - h;
        pos[posW++] = sx - h;
        pos[posW++] = sy + h;
        pos[posW++] = sx + h;
        pos[posW++] = sy + h;
        col[colW++] = argb;
        col[colW++] = argb;
        col[colW++] = argb;
        triVerts += 3;
      }
    }

    if (triVerts > 0) {
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.sublistView(pos, 0, posW),
        colors: Int32List.sublistView(col, 0, colW),
      );
      canvas.drawVertices(vertices, BlendMode.srcOver, _vertexPaint);
    }

    if (redBuf != null && redW > 0) {
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.sublistView(redBuf, 0, redW),
        _objRedPaint,
      );
    }
  }

  /// Smooth perceptual elevation ramp for `z` in [-1.5m, +2.5m].
  int _heightArgb(double z) {
    final t = ((z + 1.5) / 4.0).clamp(0.0, 1.0);
    int r, g, b;
    if (t < 0.25) {
      final u = t / 0.25;
      r = 30;
      g = (80 + 175 * u).round();
      b = 255;
    } else if (t < 0.5) {
      final u = (t - 0.25) / 0.25;
      r = (30 + 30 * u).round();
      g = 255;
      b = (255 * (1.0 - u)).round();
    } else if (t < 0.75) {
      final u = (t - 0.5) / 0.25;
      r = (60 + 195 * u).round();
      g = 255;
      b = 0;
    } else {
      final u = (t - 0.75) / 0.25;
      r = 255;
      g = (255 * (1.0 - u)).round();
      b = 20;
    }
    return 0xFF000000 | (r << 16) | (g << 8) | b;
  }

  void _drawWireframeBoxes(
    Canvas canvas,
    _Camera3d camera,
    List<_Box3d> boxes,
  ) {
    final corners = scratch.boxCorners;
    final styles = objectStyles.value;
    final fallbackColor = isLight ? _boxGreenLight : _boxGreenDark;

    for (final b in boxes) {
      final hl = b.l * 0.5;
      final hw = b.w * 0.5;
      final hh = b.h * 0.5;
      final cosY = math.cos(b.yaw);
      final sinY = math.sin(b.yaw);

      const localSigns = [
        [-1.0, -1.0, -1.0],
        [1.0, -1.0, -1.0],
        [1.0, 1.0, -1.0],
        [-1.0, 1.0, -1.0],
        [-1.0, -1.0, 1.0],
        [1.0, -1.0, 1.0],
        [1.0, 1.0, 1.0],
        [-1.0, 1.0, 1.0],
      ];

      bool allValid = true;
      for (int i = 0; i < 8; i++) {
        final s = localSigns[i];
        final lx = s[0] * hl;
        final ly = s[1] * hw;
        final lz = s[2] * hh;
        final wx = b.cx + lx * cosY - ly * sinY;
        final wy = b.cy + lx * sinY + ly * cosY;
        final wz = b.cz + lz;
        final p = camera.project(wx, wy, wz);
        if (p == null) {
          allValid = false;
          break;
        }
        corners[i * 2] = p.dx;
        corners[i * 2 + 1] = p.dy;
      }
      if (!allValid) continue;

      final style = styles[b.cls];
      final boxColor = style?.color ?? fallbackColor;
      _boxPaint.color = boxColor;

      if (b.isDepthOnly) {
        for (final e in _boxEdges) {
          final a = e[0] * 2;
          final c = e[1] * 2;
          _drawDashedLine(
            canvas,
            Offset(corners[a], corners[a + 1]),
            Offset(corners[c], corners[c + 1]),
            _boxPaint,
          );
        }
      } else {
        final path = Path();
        for (final e in _boxEdges) {
          final a = e[0] * 2;
          final c = e[1] * 2;
          path.moveTo(corners[a], corners[a + 1]);
          path.lineTo(corners[c], corners[c + 1]);
        }
        canvas.drawPath(path, _boxPaint);
      }

      // Draw class + ID + distance label above top-center of the box
      double topCenterX = 0.0;
      double minTopY = double.infinity;
      for (int i = 4; i < 8; i++) {
        topCenterX += corners[i * 2];
        if (corners[i * 2 + 1] < minTopY) {
          minTopY = corners[i * 2 + 1];
        }
      }
      topCenterX *= 0.25;

      final dist = math.sqrt(b.cx * b.cx + b.cy * b.cy);
      final labelName = style?.label ?? b.cls;
      final idPart = b.id != null ? ' #${b.id}' : '';
      final labelText = '$labelName$idPart · ${dist.toStringAsFixed(1)} m';

      final tp = TextPainter(
        text: TextSpan(
          text: labelText,
          style: const TextStyle(
            fontSize: 10.0,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            height: 1.1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      const padH = 6.0;
      const padV = 3.0;
      final pillW = tp.width + padH * 2;
      final pillH = tp.height + padV * 2;
      final pillRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          topCenterX - pillW * 0.5,
          minTopY - pillH - 4.0,
          pillW,
          pillH,
        ),
        const Radius.circular(6),
      );
      canvas.drawRRect(
        pillRect,
        Paint()..color = boxColor.withValues(alpha: 0.88),
      );
      tp.paint(
        canvas,
        Offset(pillRect.left + padH, pillRect.top + padV),
      );
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const dashLen = 5.0;
    const gapLen = 4.0;
    final total = (p2 - p1).distance;
    if (total <= 0.001) return;
    final dx = (p2.dx - p1.dx) / total;
    final dy = (p2.dy - p1.dy) / total;
    double cur = 0.0;
    while (cur < total) {
      final end = math.min(cur + dashLen, total);
      canvas.drawLine(
        Offset(p1.dx + dx * cur, p1.dy + dy * cur),
        Offset(p1.dx + dx * end, p1.dy + dy * end),
        paint,
      );
      cur += dashLen + gapLen;
    }
  }

  void _drawWaypoints(
    Canvas canvas,
    Size size,
    _Camera3d camera,
    Float32List wp,
  ) {
    final count = wp.length ~/ 2;
    if (count < 2) return;

    const double ribbonHalfWidth = 0.85;
    const double wpZ = -0.2;

    final leftPts = <Offset>[];
    final rightPts = <Offset>[];
    final centerX = <double>[];
    final centerY = <double>[];
    final tangX = <double>[];
    final tangY = <double>[];

    for (int i = 0; i < count; i++) {
      final x = wp[i * 2];
      final y = wp[i * 2 + 1];

      final prevIdx = i > 0 ? i - 1 : i;
      final nextIdx = i < count - 1 ? i + 1 : i;
      var tx = wp[nextIdx * 2] - wp[prevIdx * 2];
      var ty = wp[nextIdx * 2 + 1] - wp[prevIdx * 2 + 1];
      final tLen = math.sqrt(tx * tx + ty * ty);
      if (tLen < 1e-5) continue;
      tx /= tLen;
      ty /= tLen;

      // Left-hand normal in LiDAR XY plane (+x forward, +y left)
      final nx = -ty;
      final ny = tx;

      final pL = camera.project(
        x + nx * ribbonHalfWidth,
        y + ny * ribbonHalfWidth,
        wpZ,
      );
      final pR = camera.project(
        x - nx * ribbonHalfWidth,
        y - ny * ribbonHalfWidth,
        wpZ,
      );
      if (pL == null || pR == null) continue;

      leftPts.add(pL);
      rightPts.add(pR);
      centerX.add(x);
      centerY.add(y);
      tangX.add(tx);
      tangY.add(ty);
    }

    if (leftPts.length < 2) return;

    // 1. Translucent cyan ribbon fill (matching BEV page, light/dark aware)
    final ribbonPath = Path()..moveTo(leftPts.first.dx, leftPts.first.dy);
    for (int i = 1; i < leftPts.length; i++) {
      ribbonPath.lineTo(leftPts[i].dx, leftPts[i].dy);
    }
    for (int i = rightPts.length - 1; i >= 0; i--) {
      ribbonPath.lineTo(rightPts[i].dx, rightPts[i].dy);
    }
    ribbonPath.close();

    final ribbonPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [
          const Color(0xFF00E5FF).withValues(alpha: isLight ? 0.42 : 0.50),
          const Color(0xFF0091EA).withValues(alpha: isLight ? 0.24 : 0.30),
          const Color(0xFF0091EA).withValues(alpha: isLight ? 0.08 : 0.12),
        ],
        stops: const [0.0, 0.70, 1.0],
      ).createShader(Rect.fromLTRB(0, 0, size.width, size.height));
    canvas.drawPath(ribbonPath, ribbonPaint);

    // 2. Crisp cyan left, right, and far-end borders
    final borderPaint = Paint()
      ..color = const Color(0xFF00B0FF).withValues(alpha: isLight ? 0.88 : 0.95)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round;

    final leftBorder = Path()..moveTo(leftPts.first.dx, leftPts.first.dy);
    final rightBorder = Path()..moveTo(rightPts.first.dx, rightPts.first.dy);
    for (int i = 1; i < leftPts.length; i++) {
      leftBorder.lineTo(leftPts[i].dx, leftPts[i].dy);
      rightBorder.lineTo(rightPts[i].dx, rightPts[i].dy);
    }
    canvas.drawPath(leftBorder, borderPaint);
    canvas.drawPath(rightBorder, borderPaint);
    canvas.drawLine(leftPts.last, rightPts.last, borderPaint);

    // 3. Directional chevron arrows along the ribbon centerline
    final chevronPaint = Paint()
      ..color = isLight
          ? const Color(0xFF0284C7).withValues(alpha: 0.70)
          : Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    double accumDist = 0.0;
    double nextChevronDist = 2.5;
    for (int i = 1; i < centerX.length; i++) {
      final dx = centerX[i] - centerX[i - 1];
      final dy = centerY[i] - centerY[i - 1];
      accumDist += math.sqrt(dx * dx + dy * dy);
      if (accumDist >= nextChevronDist) {
        nextChevronDist += 3.5;
        final cx = centerX[i];
        final cy = centerY[i];
        final tx = tangX[i];
        final ty = tangY[i];
        final nx = -ty;
        final ny = tx;

        const chevHalfW = 0.36;
        const chevBack = 0.32;
        final tip = camera.project(cx + tx * 0.15, cy + ty * 0.15, wpZ);
        final leftWing = camera.project(
          cx - tx * chevBack + nx * chevHalfW,
          cy - ty * chevBack + ny * chevHalfW,
          wpZ,
        );
        final rightWing = camera.project(
          cx - tx * chevBack - nx * chevHalfW,
          cy - ty * chevBack - ny * chevHalfW,
          wpZ,
        );
        if (tip != null && leftWing != null && rightWing != null) {
          final chevPath = Path()
            ..moveTo(leftWing.dx, leftWing.dy)
            ..lineTo(tip.dx, tip.dy)
            ..lineTo(rightWing.dx, rightWing.dy);
          canvas.drawPath(chevPath, chevronPaint);
        }
      }
    }
  }

  void _drawEgoAxes(Canvas canvas, _Camera3d camera) {
    final origin = camera.project(0, 0, 0);
    if (origin == null) return;

    void drawAxis(double x, double y, double z, Color color) {
      final tip = camera.project(x, y, z);
      if (tip == null) return;
      _axisPaint.color = color;
      canvas.drawLine(origin, tip, _axisPaint);
    }

    drawAxis(1.6, 0, 0, const Color(0xFFFF3B30)); // +X forward (Red)
    drawAxis(0, 1.6, 0, const Color(0xFF22C55E)); // +Y left (Green)
    drawAxis(0, 0, 1.5, const Color(0xFF3B82F6)); // +Z up (Blue)

    canvas.drawCircle(origin, 3.0, Paint()..color = const Color(0xFF94A3B8));
  }

  @override
  bool shouldRepaint(covariant _Depth3dPainter oldDelegate) =>
      oldDelegate.isLight != isLight;
}
