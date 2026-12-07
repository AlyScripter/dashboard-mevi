import 'package:flutter/material.dart';
// import 'package:lucide_icons_flutter/lucide_icons_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:file_picker/file_picker.dart';
import '../../../../services/data_source_service.dart';
import '../../../../services/ros_service.dart';
import '../../../../services/rosbag_player_service.dart';
import '../../navigation/widgets/in_app_notification_widget.dart';

/// Purple accent tuned for the dark glass theme (Rosbag mode / playback
/// loop) — brighter than Material `Colors.purple` so it stays legible on
/// the navy card backgrounds instead of the pale tints meant for a white
/// page.
const Color kPurpleAccent = Color(0xFFB388FF);

/// Data Source Section for Settings Page
class DataSourceSection extends StatefulWidget {
  const DataSourceSection({super.key});

  @override
  State<DataSourceSection> createState() => _DataSourceSectionState();
}

class _DataSourceSectionState extends State<DataSourceSection> {
  final DataSourceService _dataSourceService = DataSourceService();
  final RosService _rosService = RosService();
  final RosbagPlayerService _rosbagPlayerService = RosbagPlayerService();

  // Text controllers
  final _liveIpController = TextEditingController(); // Jetson IP for ROS Bridge
  final _liveCameraIpController =
      TextEditingController(); // Camera IP for web_video_server (can be different)
  final _rosbagRosUrlController = TextEditingController();

  // Available rosbag files
  List<String> _availableRosbags = [];
  String? _selectedRosbag;
  bool _loadingRosbags = false;

  // Playback options
  bool _loopPlayback = false;
  double _playbackRate = 1.0;

  // Connection status - listen to ROS service directly
  bool _isConnected = false;

  // REVISI: style light mode untuk halaman Settings — background biru,
  // kartu putih, teks/elemen di dalamnya menyesuaikan supaya tetap
  // kontras. `_isLight` di-set ulang tiap `build()`, getter-getter di
  // bawah dipakai menggantikan `AppColors.glass*` di seluruh file ini
  // supaya tidak perlu mengubah setiap widget satu per satu.
  bool _isLight = false;

  Color get _textPrimary =>
      _isLight ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
  Color get _textSecondary =>
      _isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
  Color get _surfaceAlt => _isLight
      ? const Color(0xFFF8FAFC)
      : Colors.white.withValues(alpha: 0.04);
  Color get _dividerClr => _isLight
      ? const Color(0xFFE2E8F0)
      : Colors.white.withValues(alpha: 0.08);
  Color get _accentBlue =>
      _isLight ? const Color(0xFF2563EB) : const Color(0xFF60A5FA);
  Color get _inputBg =>
      _isLight ? const Color(0xFFF8FAFC) : const Color(0xFF1A202C);
  Color get _cardBg => _isLight ? Colors.white : const Color(0xFF141922);
  Color get _cardBorder => _isLight
      ? const Color(0xFFE2E8F0)
      : Colors.white.withValues(alpha: 0.08);

  @override
  void initState() {
    super.initState();
    _initializeService();
    _listenToConnectionStatus();
  }

  Future<void> _initializeService() async {
    await _dataSourceService.initialize();
    _loadSettings();
    _loadAvailableRosbags();
    // Get initial connection status
    _isConnected = _rosService.isConnected;
    // Check if rosbag is already playing
    _checkRosbagStatus();
  }

  Future<void> _checkRosbagStatus() async {
    final isPlaying = await _rosbagPlayerService.isRosbagPlaying();
    if (isPlaying && !_rosbagPlayerService.isPlaying) {
      // Rosbag is playing but service doesn't know - sync state
      setState(() {
        _showSnackBar('⚠️ Rosbag sedang berjalan dari proses sebelumnya');
      });
    }
  }

  void _listenToConnectionStatus() {
    // Listen to ROS connection stream for real-time updates
    _rosService.connectionStream.listen((connected) {
      if (mounted) {
        setState(() {
          _isConnected = connected;
        });
        // Also update the data source service
        _dataSourceService.setConnectionStatus(connected);
      }
    });
  }

  void _loadSettings() {
    setState(() {
      // Extract IP from ROS URL for Jetson (ws://IP:9090 -> IP)
      final rosUrl = _dataSourceService.liveRosUrl;
      if (rosUrl.isNotEmpty) {
        final ip = _extractIpFromUrl(rosUrl);
        _liveIpController.text = ip;
      }

      // Load camera IP (may be different from Jetson IP)
      final cameraIp = _dataSourceService.liveCameraIp;
      if (cameraIp.isNotEmpty) {
        _liveCameraIpController.text = cameraIp;
      } else {
        // Fallback: extract from camera URL
        final cameraUrl = _dataSourceService.liveCameraUrl;
        if (cameraUrl.isNotEmpty) {
          _liveCameraIpController.text = _extractIpFromHttpUrl(cameraUrl);
        }
      }

      _rosbagRosUrlController.text = _dataSourceService.rosbagRosUrl;
      if (_dataSourceService.rosbagFile.isNotEmpty) {
        _selectedRosbag = _dataSourceService.rosbagFile.split('/').last;
      }

      // Load loop and rate options
      _loopPlayback = _dataSourceService.rosbagLoop;
      _playbackRate = _dataSourceService.rosbagRate;
    });
  }

  String _extractIpFromUrl(String url) {
    // Extract IP from ws://192.168.1.100:9090 -> 192.168.1.100
    final regex = RegExp(r'ws://([^:]+)');
    final match = regex.firstMatch(url);
    return match?.group(1) ?? '';
  }

  String _extractIpFromHttpUrl(String url) {
    // Extract IP from http://192.168.1.100:8080/... -> 192.168.1.100
    final regex = RegExp(r'http://([^:]+)');
    final match = regex.firstMatch(url);
    return match?.group(1) ?? '';
  }

  Future<void> _loadAvailableRosbags() async {
    setState(() => _loadingRosbags = true);
    try {
      final files = await _rosbagPlayerService.listRosbagFiles();
      setState(() {
        _availableRosbags = files;
        _loadingRosbags = false;
        if (_selectedRosbag == null || !_availableRosbags.contains(_selectedRosbag)) {
          if (_availableRosbags.isNotEmpty) {
            _selectedRosbag = _availableRosbags.first;
            _dataSourceService.setRosbagSettings(rosbagFile: _selectedRosbag);
          }
        }
      });
    } catch (e) {
      setState(() => _loadingRosbags = false);
    }
  }

  @override
  void dispose() {
    _liveIpController.dispose();
    _liveCameraIpController.dispose();
    _rosbagRosUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _isLight = Theme.of(context).brightness == Brightness.light;
    return ListenableBuilder(
      listenable: _dataSourceService,
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _cardBorder, width: 1),
            boxShadow: _isLight
                ? const [
                    BoxShadow(
                      color: Color(0x080F172A),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // 1. Connection status
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildTopActionBar(),
                            const SizedBox(height: 10),
                            _buildStatusBadge(),
                          ],
                        ),

                        // 2. Connection mode
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionLabel('Connection mode'),
                            const SizedBox(height: 10),
                            _buildModeSelector(),
                          ],
                        ),

                        // 3. Mode-specific settings (spread evenly)
                        if (_dataSourceService.mode == DataSourceMode.live)
                          _buildLiveSettings()
                        else ...[
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionLabel('Rosbag playback'),
                              const SizedBox(height: 10),
                              _buildCompactTextField(
                                controller: _rosbagRosUrlController,
                                label: 'Local ROS Bridge',
                                hint: 'ws://localhost:9090',
                                icon: LucideIcons.globe,
                                hintColor: _textSecondary,
                              ),
                              const SizedBox(height: 10),
                              _buildRosbagDropdown(),
                            ],
                          ),
                          _buildPlaybackOptions(),
                          _buildPlaybackControlsNew(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildTipCard(
                                'Camera stream otomatis dari web_video_server. Pastikan Docker running.',
                                kPurpleAccent,
                              ),
                              const SizedBox(height: 12),
                              _buildSaveButton(onSave: _saveRosbagSettings),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildTopActionBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildSectionLabel('Connection status'),
        _buildReconnectButton(),
      ],
    );
  }

  Widget _buildReconnectButton() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _handleManualReconnect,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _isLight
                ? const Color(0xFFEFF6FF)
                : _accentBlue.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _isLight
                  ? const Color(0xFFBFDBFE)
                  : _accentBlue.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.refreshCw, size: 13, color: _accentBlue),
              const SizedBox(width: 6),
              Text(
                'Reconnect',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _accentBlue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge() {
    // Use local _isConnected which is synced with RosService
    final isConnected = _isConnected || _rosService.isConnected;
    final isLive = _dataSourceService.mode == DataSourceMode.live;
    final isRosbagPlaying = _rosbagPlayerService.isPlaying;

    // Determine status text and color
    String statusText;
    Color statusColor;
    Color bgColor;
    Color borderColor;

    if (isConnected) {
      statusText = 'Connected';
      statusColor =
          _isLight ? const Color(0xFF16A34A) : Colors.greenAccent.shade400;
      bgColor = _isLight
          ? const Color(0xFFF0FDF4)
          : Colors.greenAccent.shade400.withValues(alpha: 0.08);
      borderColor = _isLight
          ? const Color(0xFFBBF7D0)
          : Colors.greenAccent.shade400.withValues(alpha: 0.35);
    } else {
      statusText = 'Disconnected';
      statusColor =
          _isLight ? const Color(0xFFEA580C) : Colors.orange.shade300;
      bgColor = _isLight
          ? const Color(0xFFFFFBEB)
          : Colors.orange.shade400.withValues(alpha: 0.12);
      borderColor = _isLight
          ? const Color(0xFFFDE68A)
          : Colors.orange.shade400.withValues(alpha: 0.4);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          // Animated connection indicator
          _AnimatedConnectionDot(isConnected: isConnected),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _dataSourceService.modeDisplayName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      statusText,
                      style: TextStyle(fontSize: 11, color: statusColor),
                    ),
                    if (!isLive && isRosbagPlaying) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: kPurpleAccent.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '▶ Playing',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: kPurpleAccent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Icon(
            isLive ? LucideIcons.car : LucideIcons.circlePlay,
            size: 20,
            color: statusColor,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: _textSecondary,
      ),
    );
  }

  Widget _buildModeSelector() {
    return Row(
      children: [
        Expanded(
          child: _buildModeOption(
            mode: DataSourceMode.live,
            icon: LucideIcons.car,
            title: 'Live',
            subtitle: 'Vehicle Stream',
            color: _accentBlue,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildModeOption(
            mode: DataSourceMode.rosbag,
            icon: LucideIcons.circlePlay,
            title: 'Rosbag',
            subtitle: 'Playback',
            color: kPurpleAccent,
          ),
        ),
      ],
    );
  }

  Widget _buildModeOption({
    required DataSourceMode mode,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    final isSelected = _dataSourceService.mode == mode;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _setMode(mode),
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.14) : _surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color.withValues(alpha: 0.5) : _dividerClr,
              width: isSelected ? 1.2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: isSelected ? color : _textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? color : _textSecondary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 10,
                        color: isSelected
                            ? color.withValues(alpha: 0.7)
                            : _textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected) Icon(LucideIcons.check, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLiveSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('Live connection'),
        const SizedBox(height: 10),

        // Quick IP presets
        _buildQuickIpPresets(),
        const SizedBox(height: 10),

        // Jetson IP input field (for ROS Bridge - vehicle data)
        _buildCompactTextField(
          controller: _liveIpController,
          label: 'Jetson IP (ROS Bridge)',
          hint: '192.168.1.101',
          icon: LucideIcons.server,
        ),
        const SizedBox(height: 8),

        // Camera IP input field (for web_video_server - ZED 2i)
        _buildCompactTextField(
          controller: _liveCameraIpController,
          label: 'Camera IP (ZED 2i / Laptop)',
          hint: '192.168.1.100',
          icon: LucideIcons.camera,
        ),
        const SizedBox(height: 8),

        // Display generated URLs
        _buildGeneratedUrlsInfo(),
        const SizedBox(height: 14),

        _buildTipCard(
          'Jetson IP untuk ROS Bridge (data sensor, navigasi). Camera IP untuk web_video_server (ZED 2i). Bisa dari device berbeda!',
          _accentBlue,
        ),
        const SizedBox(height: 14),

        _buildSaveButton(onSave: _saveLiveSettings),
      ],
    );
  }

  Widget _buildGeneratedUrlsInfo() {
    final jetsonIp = _liveIpController.text.trim();
    final cameraIp = _liveCameraIpController.text.trim();
    final hasJetsonIp = jetsonIp.isNotEmpty;
    final hasCameraIp = cameraIp.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _dividerClr),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.info, size: 14, color: _textSecondary),
              const SizedBox(width: 6),
              Text(
                'Generated URLs',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildUrlRow(
            'ROS Bridge (Jetson)',
            hasJetsonIp ? 'ws://$jetsonIp:9090' : 'ws://[Jetson IP]:9090',
            LucideIcons.globe,
          ),
          const SizedBox(height: 4),
          _buildUrlRow(
            'Camera (Laptop)',
            hasCameraIp
                ? 'http://$cameraIp:8080/stream?topic=/zed/...'
                : 'http://[Camera IP]:8080/stream?topic=...',
            LucideIcons.camera,
          ),
        ],
      ),
    );
  }

  Widget _buildUrlRow(String label, String url, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 12, color: _textSecondary),
        const SizedBox(width: 6),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 10,
            color: _textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            url,
            style: TextStyle(
              fontSize: 10,
              color: _accentBlue,
              fontFamily: 'monospace',
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickIpPresets() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _accentBlue.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentBlue.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.zap, size: 12, color: _accentBlue),
              const SizedBox(width: 6),
              Text(
                'Quick Presets',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _accentBlue,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildPresetChip('Laptop (192.168.1.100)', '192.168.1.100'),
              _buildPresetChip('MEVI Car (192.168.4.1)', '192.168.4.1'),
              _buildPresetChip('Local (localhost)', 'localhost'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPresetChip(String label, String ip) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _liveIpController.text = ip;
          });
          _showSnackBar('Preset applied: $label');
        },
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _inputBg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _accentBlue.withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.wifi, size: 10, color: _accentBlue),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: _accentBlue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRosbagSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('Rosbag playback'),
        const SizedBox(height: 10),

        // 2-column row: Local ROS Bridge & Rosbag File side-by-side
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _buildCompactTextField(
                controller: _rosbagRosUrlController,
                label: 'Local ROS Bridge',
                hint: 'ws://localhost:9090',
                icon: LucideIcons.globe,
                hintColor: _textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _buildRosbagDropdown()),
          ],
        ),
        const SizedBox(height: 14),

        // Playback options
        _buildPlaybackOptions(),
        const SizedBox(height: 14),

        // Playback controls with real Docker integration
        _buildPlaybackControlsNew(),
        const SizedBox(height: 14),

        _buildTipCard(
          'Camera stream otomatis dari web_video_server. Pastikan Docker running.',
          kPurpleAccent,
        ),
        const SizedBox(height: 14),

        _buildSaveButton(onSave: _saveRosbagSettings),
      ],
    );
  }

  Widget _buildRosbagDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Rosbag File',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: _textSecondary,
              ),
            ),
            const Spacer(),
            // Upload button
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _uploadRosbagToContainer,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.upload, size: 14, color: _accentBlue),
                      const SizedBox(width: 4),
                      Text(
                        'Upload',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: _accentBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Refresh button
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _loadAvailableRosbags,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: _loadingRosbags
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _textSecondary,
                          ),
                        )
                      : Icon(
                          LucideIcons.refreshCw,
                          size: 14,
                          color: _textSecondary,
                        ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _dividerClr),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.file, size: 16, color: _textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: _availableRosbags.isEmpty
                    ? Text(
                        _loadingRosbags
                            ? 'Loading...'
                            : 'No rosbags found (is Docker running?)',
                        style: TextStyle(fontSize: 12, color: _textSecondary),
                      )
                    : DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _availableRosbags.contains(_selectedRosbag)
                              ? _selectedRosbag
                              : null,
                          hint: Text(
                            'Select rosbag file...',
                            style: TextStyle(
                              fontSize: 12,
                              color: _textSecondary,
                            ),
                          ),
                          style: TextStyle(fontSize: 12, color: _textPrimary),
                          dropdownColor: _inputBg,
                          items: _availableRosbags.map((file) {
                            return DropdownMenuItem(
                              value: file,
                              child: Text(
                                file,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _textPrimary,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() => _selectedRosbag = value);
                            if (value != null) {
                              _dataSourceService.setRosbagSettings(
                                rosbagFile: value,
                              );
                            }
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaybackOptions() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _dividerClr),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Loop checkbox
          InkWell(
            onTap: () => setState(() => _loopPlayback = !_loopPlayback),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: _loopPlayback
                    ? kPurpleAccent.withValues(alpha: 0.16)
                    : _inputBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: _loopPlayback
                      ? kPurpleAccent.withValues(alpha: 0.55)
                      : _dividerClr,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _loopPlayback
                        ? LucideIcons.squareCheck
                        : LucideIcons.square,
                    size: 15,
                    color: _loopPlayback ? kPurpleAccent : _textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Loop playback',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _loopPlayback
                          ? kPurpleAccent
                          : _textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Playback rate
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _inputBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _dividerClr),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.gauge, size: 15, color: _textSecondary),
                const SizedBox(width: 8),
                Text(
                  'Speed:',
                  style: TextStyle(fontSize: 12, color: _textSecondary),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<double>(
                      isExpanded: true,
                      isDense: true,
                      value: _playbackRate,
                      style: TextStyle(fontSize: 12, color: _textPrimary),
                      dropdownColor: _inputBg,
                      items: [
                        DropdownMenuItem(
                          value: 0.25,
                          child: Text(
                            '0.25x',
                            style: TextStyle(color: _textPrimary),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 0.5,
                          child: Text(
                            '0.5x',
                            style: TextStyle(color: _textPrimary),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 1.0,
                          child: Text(
                            '1.0x',
                            style: TextStyle(color: _textPrimary),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 1.5,
                          child: Text(
                            '1.5x',
                            style: TextStyle(color: _textPrimary),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 2.0,
                          child: Text(
                            '2.0x',
                            style: TextStyle(color: _textPrimary),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _playbackRate = value);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaybackControlsNew() {
    return ListenableBuilder(
      listenable: _rosbagPlayerService,
      builder: (context, _) {
        final isPlaying = _rosbagPlayerService.isPlaying;
        final isLoading = _rosbagPlayerService.isLoading;
        final statusMessage = _rosbagPlayerService.statusMessage;
        final hasRosbag =
            _selectedRosbag != null && _selectedRosbag!.isNotEmpty;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isPlaying
                ? Colors.greenAccent.shade400.withValues(alpha: 0.08)
                : _surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isPlaying
                  ? Colors.greenAccent.shade400.withValues(alpha: 0.35)
                  : _dividerClr,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isPlaying ? LucideIcons.play : LucideIcons.circlePlay,
                    size: 16,
                    color: isPlaying
                        ? Colors.greenAccent.shade400
                        : kPurpleAccent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isPlaying ? 'Now Playing' : 'Playback Control',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isPlaying
                                ? Colors.greenAccent.shade400
                                : _textPrimary,
                          ),
                        ),
                        if (statusMessage.isNotEmpty)
                          Text(
                            statusMessage,
                            style: TextStyle(
                              fontSize: 11,
                              color: _textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Play/Stop buttons
                  if (isLoading)
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kPurpleAccent.withValues(alpha: 0.85),
                      ),
                    )
                  else ...[
                    _buildControlButton(
                      icon: isPlaying ? LucideIcons.pause : LucideIcons.play,
                      label: isPlaying ? 'Pause' : 'Play',
                      color: isPlaying ? Colors.orange : Colors.green,
                      onTap: hasRosbag ? _handlePlayPause : null,
                    ),
                    const SizedBox(width: 8),
                    _buildControlButton(
                      icon: LucideIcons.square,
                      label: 'Stop',
                      color: Colors.red,
                      onTap: isPlaying ? _handleStop : null,
                    ),
                  ],
                ],
              ),
              if (!hasRosbag && !isPlaying)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    '↑ Select a rosbag file first',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.orange.shade300,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required Color color,
    VoidCallback? onTap,
  }) {
    final isEnabled = onTap != null;
    // REVISI: light mode → tombol disabled pakai bg abu-abu terang +
    // teks/ikon abu-abu gelap (bukan putih di atas abu-abu terang yang
    // nyaris tak terlihat).
    final fgClr = isEnabled ? Colors.white : _textSecondary;

    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isEnabled ? color : _dividerClr,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: fgClr),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fgClr,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handlePlayPause() async {
    if (_rosbagPlayerService.isPlaying) {
      await _rosbagPlayerService.stop();
      _rosService.setStreamingActive(false);
    } else {
      // 1. Verifikasi koneksi ROS Bridge sebelum play
      if (!_rosService.isConnected) {
        _showSnackBar(
          'ROS Bridge belum terhubung. Pastikan rosbridge aktif dan tekan Save & Apply terlebih dahulu.',
          title: 'Koneksi Belum Terhubung',
          kind: NotificationKind.warning,
        );
        return;
      }

      if (_selectedRosbag == null || _selectedRosbag!.isEmpty) {
        _showSnackBar(
          'Silakan pilih file rosbag terlebih dahulu',
          title: 'Rosbag Belum Dipilih',
          kind: NotificationKind.warning,
        );
        return;
      }

      // 2. Simpan preferensi loop dan rate terkini
      await _dataSourceService.setRosbagSettings(
        rosbagFile: _selectedRosbag,
        loop: _loopPlayback,
        rate: _playbackRate,
      );

      final success = await _rosbagPlayerService.play(
        rosbagFile: _selectedRosbag!,
        loop: _loopPlayback,
        rate: _playbackRate,
      );

      if (success) {
        _rosService.setStreamingActive(true);
        _showSnackBar(
          'Memutar stream: $_selectedRosbag (Loop: ${_loopPlayback ? "On" : "Off"}, Kecepatan: ${_playbackRate}x)',
          title: 'Stream Playback',
          kind: NotificationKind.success,
        );
      } else {
        _showSnackBar(
          'Gagal memutar: ${_rosbagPlayerService.lastError}',
          title: 'Playback Gagal',
          kind: NotificationKind.error,
        );
      }
    }
  }

  Future<void> _handleStop() async {
    await _rosbagPlayerService.stop();
    _rosService.setStreamingActive(false);
    _showSnackBar(
      'Pemutaran stream dihentikan & visualisasi dashboard dinonaktifkan',
      title: 'Playback Berhenti',
      kind: NotificationKind.info,
    );
  }

  Widget _buildCompactTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    Color? hintColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: _textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          child: TextField(
            controller: controller,
            style: TextStyle(fontSize: 12, color: _textPrimary),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                fontSize: 12,
                color: hintColor ?? _textSecondary,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 12, right: 8),
                child: Icon(icon, size: 16, color: _textSecondary),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 0),
              filled: true,
              fillColor: _surfaceAlt,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: _dividerClr),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: _dividerClr),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: _accentBlue, width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactFilePicker({
    required String label,
    required String value,
    required IconData icon,
    required List<String> extensions,
    required Function(String) onPicked,
  }) {
    final hasValue = value.isNotEmpty;
    final fileName = hasValue ? value.split('/').last : 'Select file...';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: _textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            // Text field for manual path input
            Expanded(
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: TextEditingController(text: value),
                  onChanged: (text) {
                    if (text.isNotEmpty) {
                      onPicked(text);
                    }
                  },
                  style: TextStyle(fontSize: 12, color: _textPrimary),
                  decoration: InputDecoration(
                    hintText: hasValue ? fileName : '/path/to/file...',
                    hintStyle: TextStyle(fontSize: 12, color: _textSecondary),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 12, right: 8),
                      child: Icon(icon, size: 16, color: _textSecondary),
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 0),
                    filled: true,
                    fillColor: _surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _dividerClr),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _dividerClr),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _accentBlue, width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Browse button
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _pickFile(extensions, onPicked),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: _accentBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _accentBlue.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.folderOpen,
                        size: 14,
                        color: _accentBlue,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Browse',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _accentBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTipCard(String content, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            LucideIcons.lightbulb,
            size: 14,
            color: color.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              content,
              style: TextStyle(
                fontSize: 11,
                color: _textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton({required VoidCallback onSave}) {
    return SizedBox(
      width: double.infinity,
      height: 38,
      child: ElevatedButton(
        onPressed: onSave,
        style: ElevatedButton.styleFrom(
          backgroundColor: _accentBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.save, size: 14),
            SizedBox(width: 6),
            Text(
              'Save & Apply',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  // Actions
  Future<void> _setMode(DataSourceMode mode) async {
    // Disconnect first for clean switch
    _rosService.disconnect();
    await Future.delayed(const Duration(milliseconds: 500));

    await _dataSourceService.setMode(mode);
    _reconnect();
  }

  void _reconnect() {
    // Ensure clean disconnect before reconnecting
    _rosService.disconnect();
    Future.delayed(const Duration(milliseconds: 300), () {
      _rosService.reconnect(_dataSourceService.currentRosUrl);
    });
  }

  Future<void> _handleManualReconnect() async {
    _showSnackBar(
      'Menghubungkan ke ${_dataSourceService.currentRosUrl}...',
      title: 'Menghubungkan ke ROS',
      kind: NotificationKind.info,
    );
    _reconnect();
    await Future.delayed(const Duration(seconds: 2));
    if (_rosService.isConnected) {
      _showSnackBar(
        'Terhubung ke ROS Bridge successfully!',
        title: 'Koneksi Berhasil',
        kind: NotificationKind.success,
      );
    } else {
      _showSnackBar(
        'Koneksi gagal. Periksa apakah rosbridge sedang berjalan.',
        title: 'Koneksi Gagal',
        kind: NotificationKind.error,
      );
    }
  }

  Future<void> _saveLiveSettings() async {
    // Validate IPs
    final jetsonIp = _liveIpController.text.trim();
    final cameraIp = _liveCameraIpController.text.trim();

    if (jetsonIp.isEmpty) {
      _showSnackBar(
        'Harap masukkan alamat IP Jetson',
        title: 'Input Tidak Lengkap',
        kind: NotificationKind.warning,
      );
      return;
    }

    if (cameraIp.isEmpty) {
      _showSnackBar(
        'Harap masukkan alamat IP Camera',
        title: 'Input Tidak Lengkap',
        kind: NotificationKind.warning,
      );
      return;
    }

    // Generate URLs from separate IPs
    final rosUrl = 'ws://$jetsonIp:9090';

    await _dataSourceService.setLiveUrls(rosUrl: rosUrl, cameraIp: cameraIp);

    if (_dataSourceService.mode == DataSourceMode.live) {
      _showSnackBar(
        'Menghubungkan ke Jetson ($jetsonIp)...',
        title: 'Menghubungkan ke ROS',
        kind: NotificationKind.info,
      );
      _reconnect();
      await Future.delayed(const Duration(seconds: 2));
      if (_rosService.isConnected) {
        _rosService.setStreamingActive(true);
        _showSnackBar(
          'Terhubung! Stream aktif. ROS: $jetsonIp, Camera: $cameraIp',
          title: 'Koneksi Berhasil',
          kind: NotificationKind.success,
        );
      } else {
        _rosService.setStreamingActive(false);
        _showSnackBar(
          'Koneksi gagal. Periksa IP dan port Jetson. Dashboard tidak akan render data sampai ROS terhubung.',
          title: 'Koneksi Gagal',
          kind: NotificationKind.error,
        );
      }
    } else {
      _showSnackBar(
        'Pengaturan Live stream berhasil disimpan',
        title: 'Pengaturan Disimpan',
        kind: NotificationKind.success,
      );
    }
  }

  Future<void> _saveRosbagSettings() async {
    // Validate URL
    final rosUrl = _rosbagRosUrlController.text.trim();

    if (rosUrl.isEmpty || !rosUrl.startsWith('ws://')) {
      _showSnackBar(
        'URL ROS tidak valid. Harus diawali dengan ws://',
        title: 'Format URL Salah',
        kind: NotificationKind.warning,
      );
      return;
    }

    await _dataSourceService.setRosbagSettings(
      rosUrl: rosUrl,
      rosbagFile: _selectedRosbag,
      loop: _loopPlayback,
      rate: _playbackRate,
    );

    if (_dataSourceService.mode == DataSourceMode.rosbag) {
      _showSnackBar(
        'Menghubungkan ke $rosUrl & menerapkan konfigurasi...',
        title: 'Menghubungkan ke ROS',
        kind: NotificationKind.info,
      );
      _reconnect();
      await Future.delayed(const Duration(seconds: 2));
      if (_rosService.isConnected) {
        // Alur Sesuai Permintaan: Stream dan render di dashboard baru diaktifkan jika ROSBridge terhubung dan Save & Apply ditekan
        _rosService.setStreamingActive(true);
        _showSnackBar(
          'Terhubung ke ROS Bridge! Stream & render dashboard diaktifkan (Loop: ${_loopPlayback ? "Aktif" : "Mati"}, Kecepatan: ${_playbackRate}x).',
          title: 'Pengaturan Diterapkan',
          kind: NotificationKind.success,
        );
      } else {
        _rosService.setStreamingActive(false);
        _showSnackBar(
          'Koneksi gagal. ROS Bridge belum terhubung, dashboard tidak akan merender sebelum rosbridge berjalan.',
          title: 'Koneksi Gagal',
          kind: NotificationKind.error,
        );
      }
    } else {
      _showSnackBar(
        'Pengaturan Rosbag berhasil disimpan',
        title: 'Pengaturan Disimpan',
        kind: NotificationKind.success,
      );
    }
  }

  Future<void> _pickFile(
    List<String> extensions,
    Function(String) onPicked,
  ) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensions,
        dialogTitle: 'Select File',
      );

      if (result != null && result.files.isNotEmpty) {
        final path = result.files.first.path;
        if (path != null) {
          onPicked(path);
        }
      }
    } catch (e) {
      _showSnackBar('Error selecting file: $e');
    }
  }

  /// Upload rosbag file to Docker container
  Future<void> _uploadRosbagToContainer() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['bag'],
        dialogTitle: 'Select Rosbag File to Upload',
      );

      if (result != null && result.files.isNotEmpty) {
        final path = result.files.first.path;
        if (path != null) {
          // Show loading
          _showSnackBar(
            'Sedang mengunggah file rosbag ke Docker container...',
            title: 'Mengunggah File',
            kind: NotificationKind.info,
          );

          final success = await _rosbagPlayerService.copyRosbagToContainer(
            path,
          );

          if (success) {
            _showSnackBar(
              'File rosbag berhasil diunggah ke container!',
              title: 'Upload Berhasil',
              kind: NotificationKind.success,
            );
            // Reload the list
            await _loadAvailableRosbags();
            // Select the newly uploaded file
            final filename = path.split('/').last;
            setState(() => _selectedRosbag = filename);
            _dataSourceService.setRosbagSettings(rosbagFile: filename);
          } else {
            _showSnackBar(
              'Gagal mengunggah: ${_rosbagPlayerService.lastError}',
              title: 'Upload Gagal',
              kind: NotificationKind.error,
            );
          }
        }
      }
    } catch (e) {
      _showSnackBar('Error uploading file: $e');
    }
  }

  void _showSnackBar(
    String message, {
    String? title,
    NotificationKind? kind,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!mounted) return;

    // Automatic inference if title/kind are not explicitly provided
    final lower = message.toLowerCase();
    NotificationKind resolvedKind = kind ?? NotificationKind.info;
    String? resolvedTitle = title;

    if (kind == null) {
      if (message.contains('❌') ||
          lower.contains('fail') ||
          lower.contains('failed') ||
          lower.contains('gagal') ||
          lower.contains('error') ||
          lower.contains('connection failed') ||
          lower.contains('tidak dapat terhubung')) {
        resolvedKind = NotificationKind.error;
        resolvedTitle ??= 'Koneksi Gagal';
      } else if (message.contains('✅') ||
          message.contains('✔') ||
          lower.contains('success') ||
          lower.contains('connected!') ||
          lower.contains('connected successfully') ||
          lower.contains('berhasil') ||
          lower.contains('terhubung')) {
        resolvedKind = NotificationKind.success;
        resolvedTitle ??= 'Koneksi Berhasil';
      } else if (message.contains('⚠️') ||
          lower.contains('warning') ||
          lower.contains('please enter') ||
          lower.contains('invalid') ||
          lower.contains('belum') ||
          lower.contains('harap')) {
        resolvedKind = NotificationKind.warning;
        resolvedTitle ??= 'Peringatan';
      } else if (lower.contains('reconnecting') ||
          lower.contains('menghubungkan') ||
          lower.contains('playing') ||
          lower.contains('stopped') ||
          lower.contains('uploading') ||
          lower.contains('preset')) {
        resolvedKind = NotificationKind.info;
        resolvedTitle ??= 'Informasi';
      }
    }

    // Bersihkan emoji di awal pesan agar tampilan kartu rapi berdampingan dengan icon badge
    final cleanMessage = message
        .replaceAll(RegExp(r'^[❌⚠️✅✔?]+\s*'), '')
        .trim();

    CenterNotification.show(
      context,
      title: resolvedTitle,
      message: cleanMessage.isNotEmpty ? cleanMessage : message,
      kind: resolvedKind,
      duration: duration,
    );
  }
}

/// Animated connection dot with pulse effect when connected
class _AnimatedConnectionDot extends StatefulWidget {
  final bool isConnected;

  const _AnimatedConnectionDot({required this.isConnected});

  @override
  State<_AnimatedConnectionDot> createState() => _AnimatedConnectionDotState();
}

class _AnimatedConnectionDotState extends State<_AnimatedConnectionDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _animation = Tween<double>(
      begin: 0.4,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    if (widget.isConnected) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(_AnimatedConnectionDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isConnected != oldWidget.isConnected) {
      if (widget.isConnected) {
        _controller.repeat(reverse: true);
      } else {
        _controller.stop();
        _controller.reset();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.isConnected
                ? Colors.greenAccent.shade400
                : Colors.orange.shade300,
            boxShadow: widget.isConnected
                ? [
                    BoxShadow(
                      color: Colors.green.withValues(
                        alpha: _animation.value * 0.5,
                      ),
                      blurRadius: 6,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
        );
      },
    );
  }
}
