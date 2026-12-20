import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';
import 'timeline_scrubber.dart';
import 'volume_slider.dart';
import 'speed_menu.dart';
import 'audio_subtitle_dialog.dart';
import 'video_controls_sheet.dart';

class GlassControlsBar extends StatelessWidget {
  const GlassControlsBar({super.key});

  bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<FEPlayerController>();
    final remaining = controller.duration - controller.position;
    final rightTime = controller.showRemainingTime
        ? "-${controller.formatDuration(remaining.isNegative ? Duration.zero : remaining)}"
        : controller.formatDuration(controller.duration);

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          decoration: BoxDecoration(
            color: const Color(0xCC0B1120),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withOpacity(0.14),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.45),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 680;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2),
                    child: TimelineScrubber(),
                  ),
                  const SizedBox(height: 10),
                  if (isCompact)
                    _buildCompactToolbar(context, controller, rightTime)
                  else
                    _buildExpandedToolbar(context, controller, rightTime),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildExpandedToolbar(
    BuildContext context,
    FEPlayerController controller,
    String rightTime,
  ) {
    return Row(
      children: [
        if (controller.playlist.length > 1) ...[
          _OscIconButton(
            icon: Icons.skip_previous_rounded,
            tooltip: "Previous (<)",
            onTap: () => controller.playPrevious(),
          ),
          const SizedBox(width: 2),
        ],
        _PlayPauseButton(
          isPlaying: controller.isPlaying,
          onTap: () => controller.togglePlayPause(),
        ),
        if (controller.playlist.length > 1) ...[
          const SizedBox(width: 2),
          _OscIconButton(
            icon: Icons.skip_next_rounded,
            tooltip: "Next (>)",
            onTap: () => controller.playNext(),
          ),
        ],
        const SizedBox(width: 6),
        _OscIconButton(
          icon: Icons.replay_5_rounded,
          tooltip: "Back 5s (Left)",
          onTap: () => controller.seekRelative(-5),
        ),
        _OscIconButton(
          icon: Icons.forward_5_rounded,
          tooltip: "Forward 5s (Right)",
          onTap: () => controller.seekRelative(5),
        ),
        const SizedBox(width: 6),
        const VolumeControl(),
        const SizedBox(width: 10),
        Tooltip(
          message: "Click to toggle remaining time",
          child: InkWell(
            onTap: () => controller.toggleRemainingTime(),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                "${controller.formatDuration(controller.position)} / $rightTime",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
        ),
        const Spacer(),
        if (controller.abLoopA != null) ...[
          Tooltip(
            message: "Click to advance/clear A-B Loop (L)",
            child: InkWell(
              onTap: () => controller.toggleABLoop(),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.electricBlue.withOpacity(0.28),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.neonCyan.withOpacity(0.55)),
                ),
                child: Text(
                  controller.abLoopB == null ? "A→..." : "A↔B",
                  style: const TextStyle(
                    color: AppTheme.neonCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
        _OscIconButton(
          icon: Icons.subtitles_rounded,
          tooltip: "Audio & Subtitles (J / #)",
          onTap: () => AudioSubtitleDialog.show(context),
        ),
        _OscIconButton(
          icon: Icons.tune_rounded,
          tooltip: "Video Equalizer & Controls (Ctrl+Up/Down: Brightness)",
          active: controller.videoBrightness != 0 ||
              controller.contrast != 0 ||
              controller.videoZoom != 0 ||
              controller.videoRotate != 0 ||
              controller.loopFile,
          onTap: () => VideoControlsSheet.show(context),
        ),
        _OscIconButton(
          icon: Icons.camera_alt_rounded,
          tooltip: "Screenshot (S)",
          onTap: () => controller.takeScreenshot(includeSubtitles: true),
        ),
        const SizedBox(width: 4),
        const SpeedMenu(),
        const SizedBox(width: 4),
        _OscIconButton(
          icon: Icons.folder_open_rounded,
          tooltip: "Open Media File",
          onTap: () => controller.openFile(),
        ),
        if (!_isMobile)
          _OscIconButton(
            icon: Icons.push_pin_rounded,
            tooltip: "Always On Top (Shift+T)",
            active: controller.alwaysOnTop,
            onTap: () => controller.toggleAlwaysOnTop(),
          ),
        _OscIconButton(
          icon: controller.isFullscreen
              ? Icons.fullscreen_exit_rounded
              : Icons.fullscreen_rounded,
          tooltip: "Fullscreen (F / Double-Click)",
          onTap: () => controller.toggleFullscreen(),
        ),
      ],
    );
  }

  Widget _buildCompactToolbar(
    BuildContext context,
    FEPlayerController controller,
    String rightTime,
  ) {
    return Row(
      children: [
        _PlayPauseButton(
          isPlaying: controller.isPlaying,
          onTap: () => controller.togglePlayPause(),
        ),
        const SizedBox(width: 6),
        _OscIconButton(
          icon: Icons.replay_5_rounded,
          tooltip: "Back 5s",
          onTap: () => controller.seekRelative(-5),
        ),
        _OscIconButton(
          icon: Icons.forward_5_rounded,
          tooltip: "Forward 5s",
          onTap: () => controller.seekRelative(5),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            "${controller.formatDuration(controller.position)} / $rightTime",
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFamily: 'monospace',
            ),
          ),
        ),
        _OscIconButton(
          icon: Icons.subtitles_rounded,
          tooltip: "Audio & Subtitles",
          onTap: () => AudioSubtitleDialog.show(context),
        ),
        _OscIconButton(
          icon: Icons.tune_rounded,
          tooltip: "Video Equalizer & Controls",
          onTap: () => VideoControlsSheet.show(context),
        ),
        const SpeedMenu(),
        const SizedBox(width: 4),
        _OscIconButton(
          icon: controller.isFullscreen
              ? Icons.fullscreen_exit_rounded
              : Icons.fullscreen_rounded,
          tooltip: "Fullscreen",
          onTap: () => controller.toggleFullscreen(),
        ),
      ],
    );
  }
}

class _PlayPauseButton extends StatefulWidget {
  final bool isPlaying;
  final VoidCallback onTap;

  const _PlayPauseButton({required this.isPlaying, required this.onTap});

  @override
  State<_PlayPauseButton> createState() => _PlayPauseButtonState();
}

class _PlayPauseButtonState extends State<_PlayPauseButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: _isHovered
                  ? [AppTheme.neonCyan, AppTheme.electricBlue]
                  : [AppTheme.electricBlue, AppTheme.electricBlueDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(11),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: AppTheme.neonCyan.withOpacity(0.45),
                      blurRadius: 14,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : AppTheme.buttonGlow,
          ),
          child: Center(
            child: Icon(
              widget.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 23,
            ),
          ),
        ),
      ),
    );
  }
}

class _OscIconButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  const _OscIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  @override
  State<_OscIconButton> createState() => _OscIconButtonState();
}

class _OscIconButtonState extends State<_OscIconButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: widget.active
                  ? AppTheme.electricBlue.withOpacity(0.26)
                  : (_isHovered ? Colors.white.withOpacity(0.12) : Colors.transparent),
              borderRadius: BorderRadius.circular(8),
              border: widget.active
                  ? Border.all(color: AppTheme.neonCyan.withOpacity(0.55), width: 1)
                  : null,
            ),
            child: Center(
              child: Icon(
                widget.icon,
                size: 19,
                color: widget.active
                    ? AppTheme.neonCyan
                    : (_isHovered ? Colors.white : Colors.white.withOpacity(0.86)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
