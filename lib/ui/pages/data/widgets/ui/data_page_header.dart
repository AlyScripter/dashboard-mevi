import 'dart:async';
import 'package:flutter/material.dart';
// import 'package:lucide_icons/lucide_icons.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../../services/data_recorder_service.dart';
import '../../../navigation/widgets/in_app_notification_widget.dart';

class DataPageHeader extends StatefulWidget {
  final bool isConnected;

  const DataPageHeader({super.key, required this.isConnected});

  @override
  State<DataPageHeader> createState() => _DataPageHeaderState();
}

class _DataPageHeaderState extends State<DataPageHeader> {
  final DataRecorderService _recorderService = DataRecorderService();

  @override
  void initState() {
    super.initState();
    _recorderService.initialize();
  }

  void _showRecordingOptions() {
    showDialog(
      context: context,
      builder: (context) => _RecordingOptionsDialog(
        recorderService: _recorderService,
        onModeChanged: () => setState(() {}),
      ),
    );
  }

  Future<void> _toggleRecording() async {
    if (_recorderService.isRecording) {
      final path = await _recorderService.stopRecording();
      if (path != null && mounted) {
        final filename = _recorderService.currentFileName ?? 'trip.csv';
        CenterNotification.show(
          context,
          title: 'Recording Saved',
          message: '$filename\nSaved to: $path',
          kind: NotificationKind.success,
          duration: const Duration(seconds: 4),
        );
      }
    } else {
      final success = await _recorderService.startRecording();
      if (!success && mounted) {
        CenterNotification.show(
          context,
          title: 'Recording Failed',
          message: 'Failed to start recording. Check storage permissions.',
          kind: NotificationKind.error,
          duration: const Duration(seconds: 4),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    return ListenableBuilder(
      listenable: _recorderService,
      builder: (context, _) {

        // Quiet neutral surface + hairline border (no neon borders or dark shadows)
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

        // Record states
        final isRecording = _recorderService.isRecording;
        final recBg = isRecording
            ? (isLight ? const Color(0xFFFEF2F2) : const Color(0xFF231316))
            : cardBg;
        final recBorder = isRecording
            ? (isLight
                ? const Color(0xFFFCA5A5)
                : const Color(0xFFEF4444).withValues(alpha: 0.35))
            : cardBorder;

        return Row(
          children: [
            // ── Title Card: Telemetri MEVI ─────────────────────────────────
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cardBorder, width: 1.0),
                boxShadow: cardShadows,
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.activity,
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
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'MEVI Telemetry',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.isConnected
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Sensors & Control Data',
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

            const SizedBox(width: 12),

            // ── Record Control Card ────────────────────────────────────────
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: recBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: recBorder, width: 1.0),
                boxShadow: cardShadows,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: _toggleRecording,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isRecording
                            ? const Color(0xFFDC2626)
                            : (isLight
                                ? const Color(0xFFF1F5F9)
                                : Colors.white.withValues(alpha: 0.06)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isRecording ? LucideIcons.square : LucideIcons.circle,
                        size: 14,
                        color: isRecording
                            ? Colors.white
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isRecording ? 'Recording' : 'Record',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: isRecording
                              ? const Color(0xFFDC2626)
                              : textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (isRecording)
                        _RecordingTimer(recorderService: _recorderService)
                      else
                        Text(
                          _getModeLabel(_recorderService.mode),
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.2,
                            fontWeight: FontWeight.w400,
                            color: textSecondary,
                          ),
                        ),
                    ],
                  ),

                  if (isRecording) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${_recorderService.recordCount} pts',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isLight
                            ? const Color(0xFFB91C1C)
                            : const Color(0xFFFCA5A5),
                      ),
                    ),
                  ],

                  const SizedBox(width: 12),

                  // Settings button (nested radius 8px)
                  GestureDetector(
                    onTap: _showRecordingOptions,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isLight
                            ? const Color(0xFFF8FAFC)
                            : Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: cardBorder, width: 1.0),
                      ),
                      child: Icon(
                        LucideIcons.slidersHorizontal,
                        size: 16,
                        color: textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String _getModeLabel(RecordingMode mode) {
    switch (mode) {
      case RecordingMode.auto:
        return 'Auto (Goal)';
      case RecordingMode.manual:
        return 'Manual';
      case RecordingMode.continuous:
        return 'Continuous';
    }
  }
}

/// Timer widget that updates every second
class _RecordingTimer extends StatefulWidget {
  final DataRecorderService recorderService;

  const _RecordingTimer({required this.recorderService});

  @override
  State<_RecordingTimer> createState() => _RecordingTimerState();
}

class _RecordingTimerState extends State<_RecordingTimer> {
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Text(
      _formatDuration(widget.recorderService.recordingDuration),
      style: TextStyle(
        fontSize: 11,
        height: 1.2,
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: isLight ? const Color(0xFFDC2626) : const Color(0xFFF87171),
      ),
    );
  }
}

/// Dialog for recording options
class _RecordingOptionsDialog extends StatefulWidget {
  final DataRecorderService recorderService;
  final VoidCallback onModeChanged;

  const _RecordingOptionsDialog({
    required this.recorderService,
    required this.onModeChanged,
  });

  @override
  State<_RecordingOptionsDialog> createState() =>
      _RecordingOptionsDialogState();
}

class _RecordingOptionsDialogState extends State<_RecordingOptionsDialog> {
  late RecordingMode _selectedMode;
  late int _selectedInterval;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.recorderService.mode;
    _selectedInterval = widget.recorderService.recordingIntervalMs;
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    final dialogBg = isLight ? Colors.white : const Color(0xFF141922);
    final dialogBorder = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final accentClr =
        isLight ? const Color(0xFF2563EB) : const Color(0xFF60A5FA);
    final titleTextClr =
        isLight ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final secondaryTextClr =
        isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final mutedTextClr =
        isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final dividerClr = isLight
        ? const Color(0xFFE2E8F0)
        : Colors.white.withValues(alpha: 0.08);
    final unselectedOptionBg = isLight
        ? const Color(0xFFF8FAFC)
        : Colors.white.withValues(alpha: 0.03);
    final hz = (1000 / _selectedInterval).round();

    return AlertDialog(
      backgroundColor: dialogBg,
      surfaceTintColor: Colors.transparent,
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: dialogBorder, width: 1.0),
      ),
      title: Row(
        children: [
          Icon(LucideIcons.slidersHorizontal, size: 16, color: secondaryTextClr),
          const SizedBox(width: 8),
          Text(
            'Recording Settings',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: titleTextClr,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recording Mode',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: secondaryTextClr,
              ),
            ),
            const SizedBox(height: 8),
            _buildModeOption(
              RecordingMode.manual,
              'Manual',
              'Start and stop recording via button',
              LucideIcons.hand,
              accentClr: accentClr,
              titleTextClr: titleTextClr,
              secondaryTextClr: secondaryTextClr,
              unselectedOptionBg: unselectedOptionBg,
              unselectedOptionBorder: dialogBorder,
            ),
            _buildModeOption(
              RecordingMode.auto,
              'Auto (Goal-based)',
              'Record when navigating to a destination',
              LucideIcons.navigation,
              accentClr: accentClr,
              titleTextClr: titleTextClr,
              secondaryTextClr: secondaryTextClr,
              unselectedOptionBg: unselectedOptionBg,
              unselectedOptionBorder: dialogBorder,
            ),
            _buildModeOption(
              RecordingMode.continuous,
              'Continuous',
              'Record while connected to vehicle',
              LucideIcons.infinity,
              accentClr: accentClr,
              titleTextClr: titleTextClr,
              secondaryTextClr: secondaryTextClr,
              unselectedOptionBg: unselectedOptionBg,
              unselectedOptionBorder: dialogBorder,
            ),
            const SizedBox(height: 8),
            Divider(height: 1, color: dividerClr),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recording Rate',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: secondaryTextClr,
                  ),
                ),
                Text(
                  '$hz Hz · $_selectedInterval ms',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: titleTextClr,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: accentClr,
                inactiveTrackColor: dividerClr,
                thumbColor: accentClr,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayColor: accentClr.withValues(alpha: 0.14),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: Slider(
                value: _selectedInterval.toDouble(),
                min: 50,
                max: 500,
                divisions: 9,
                onChanged: (value) {
                  setState(() => _selectedInterval = value.toInt());
                },
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Higher rate produces more data points and larger files',
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: mutedTextClr,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: secondaryTextClr,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            'Cancel',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            widget.recorderService.setMode(_selectedMode);
            widget.recorderService.setRecordingInterval(_selectedInterval);
            widget.onModeChanged();
            Navigator.of(context).pop();
            CenterNotification.show(
              context,
              title: 'Settings Saved',
              message: 'Recording mode and interval updated',
              kind: NotificationKind.success,
            );
          },
          style: ElevatedButton.styleFrom(
            elevation: 0,
            backgroundColor: isLight
                ? const Color(0xFF2563EB)
                : const Color(0xFFF1F5F9),
            foregroundColor: isLight ? Colors.white : const Color(0xFF0C0F14),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            'Save',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildModeOption(
    RecordingMode mode,
    String title,
    String description,
    IconData icon, {
    required Color accentClr,
    required Color titleTextClr,
    required Color secondaryTextClr,
    required Color unselectedOptionBg,
    required Color unselectedOptionBorder,
  }) {
    final isSelected = _selectedMode == mode;

    return GestureDetector(
      onTap: () => setState(() => _selectedMode = mode),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? accentClr.withValues(alpha: 0.08)
              : unselectedOptionBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? accentClr : unselectedOptionBorder,
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? accentClr : secondaryTextClr,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: titleTextClr,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.25,
                      color: secondaryTextClr,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? accentClr : unselectedOptionBorder,
                  width: isSelected ? 4 : 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
