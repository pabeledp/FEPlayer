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

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isPortraitNarrow = w < 440;
        final isMedium = w >= 440 && w < 680;

        return ClipRRect(
          borderRadius: BorderRadius.circular(isPortraitNarrow ? 15 : 18),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              padding: EdgeInsets.fromLTRB(
                isPortraitNarrow ? 10 : (isMedium ? 12 : 16),
                isPortraitNarrow ? 10 : 12,
                isPortraitNarrow ? 10 : (isMedium ? 12 : 16),
                isPortraitNarrow ? 8 : 10,
              ),
              decoration: BoxDecoration(
                color: const Color(0xCC0B1120),
                borderRadius: BorderRadius.circular(isPortraitNarrow ? 15 : 18),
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2),
                    child: TimelineScrubber(),
                  ),
                  SizedBox(height: isPortraitNarrow ? 7 : 10),
                  if (isPortraitNarrow)
                    _buildPortraitToolbar(context, controller, rightTime, w)
                  else if (isMedium)
                    _buildMediumToolbar(context, controller, rightTime, w)
                  else
                    _buildExpandedToolbar(context, controller, rightTime),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAbLoopBadge(FEPlayerController controller) {
    return Tooltip(
      message: "Click to advance/clear A-B Loop (L)",
      child: InkWell(
        onTap: () => controller.toggleABLoop(),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: AppTheme.electricBlue.withOpacity(0.28),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.neonCyan.withOpacity(0.55)),
          ),
          child: Text(
            controller.abLoopB == null ? "A→..." : "A↔B",
            style: const TextStyle(
              color: AppTheme.neonCyan,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  bool _isEngineActive(FEPlayerController controller) =>
      controller.videoBrightness != 0 ||
      controller.contrast != 0 ||
      controller.videoZoom != 0 ||
      controller.videoRotate != 0 ||
      controller.loopFile;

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

  Widget _buildMediumToolbar(
    BuildContext context,
    FEPlayerController controller,
    String rightTime,
    double width,
  ) {
    final showPrevNext = controller.playlist.length > 1 && width >= 540;
    final showOpenBtn = width >= 510;

    return Row(
      children: [
        if (showPrevNext) ...[
          _OscIconButton(
            icon: Icons.skip_previous_rounded,
            tooltip: "Previous (<)",
            compact: true,
            onTap: () => controller.playPrevious(),
          ),
          const SizedBox(width: 2),
        ],
        _PlayPauseButton(
          isPlaying: controller.isPlaying,
          compact: true,
          onTap: () => controller.togglePlayPause(),
        ),
        if (showPrevNext) ...[
          const SizedBox(width: 2),
          _OscIconButton(
            icon: Icons.skip_next_rounded,
            tooltip: "Next (>)",
            compact: true,
            onTap: () => controller.playNext(),
          ),
        ],
        const SizedBox(width: 4),
        _OscIconButton(
          icon: Icons.replay_5_rounded,
          tooltip: "Back 5s (Left)",
          compact: true,
          onTap: () => controller.seekRelative(-5),
        ),
        _OscIconButton(
          icon: Icons.forward_5_rounded,
          tooltip: "Forward 5s (Right)",
          compact: true,
          onTap: () => controller.seekRelative(5),
        ),
        _OscIconButton(
          icon: controller.isMuted || controller.volume == 0
              ? Icons.volume_off_rounded
              : Icons.volume_up_rounded,
          tooltip: controller.isMuted ? "Unmute (M)" : "Mute (M)",
          compact: true,
          onTap: () => controller.toggleMute(),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Tooltip(
            message: "Click to toggle remaining time",
            child: InkWell(
              onTap: () => controller.toggleRemainingTime(),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  "${controller.formatDuration(controller.position)} / $rightTime",
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
          ),
        ),
        if (controller.abLoopA != null) ...[
          _buildAbLoopBadge(controller),
          const SizedBox(width: 4),
        ],
        _OscIconButton(
          icon: Icons.subtitles_rounded,
          tooltip: "Audio & Subtitles (J / #)",
          compact: true,
          onTap: () => AudioSubtitleDialog.show(context),
        ),
        _OscIconButton(
          icon: Icons.tune_rounded,
          tooltip: "Video Equalizer & Controls",
          compact: true,
          active: _isEngineActive(controller),
          onTap: () => VideoControlsSheet.show(context),
        ),
        const SizedBox(width: 2),
        const SpeedMenu(),
        const SizedBox(width: 2),
        if (showOpenBtn)
          _OscIconButton(
            icon: Icons.folder_open_rounded,
            tooltip: "Open Media File",
            compact: true,
            onTap: () => controller.openFile(),
          ),
        _MoreActionsButton(
          controller: controller,
          compact: true,
          includeMute: false,
          includeSubtitles: false,
          includeEqualizer: false,
          includeOpenFile: !showOpenBtn,
          includePrevNext: controller.playlist.length > 1 && !showPrevNext,
          includeAlwaysOnTop: !_isMobile,
        ),
        _OscIconButton(
          icon: controller.isFullscreen
              ? Icons.fullscreen_exit_rounded
              : Icons.fullscreen_rounded,
          tooltip: "Fullscreen (F / Double-Click)",
          compact: true,
          onTap: () => controller.toggleFullscreen(),
        ),
      ],
    );
  }

  Widget _buildPortraitToolbar(
    BuildContext context,
    FEPlayerController controller,
    String rightTime,
    double width,
  ) {
    final isUltraNarrow = width < 330;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Time Row (never truncated on narrow portrait windows)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                controller.formatDuration(controller.position),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                ),
              ),
              if (controller.abLoopA != null) _buildAbLoopBadge(controller),
              InkWell(
                onTap: () => controller.toggleRemainingTime(),
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  child: Text(
                    rightTime,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // Compact Control Buttons Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _PlayPauseButton(
              isPlaying: controller.isPlaying,
              compact: true,
              onTap: () => controller.togglePlayPause(),
            ),
            _OscIconButton(
              icon: Icons.replay_5_rounded,
              tooltip: "Back 5s",
              compact: true,
              onTap: () => controller.seekRelative(-5),
            ),
            _OscIconButton(
              icon: Icons.forward_5_rounded,
              tooltip: "Forward 5s",
              compact: true,
              onTap: () => controller.seekRelative(5),
            ),
            if (!isUltraNarrow) ...[
              _OscIconButton(
                icon: controller.isMuted || controller.volume == 0
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                tooltip: controller.isMuted ? "Unmute (M)" : "Mute (M)",
                compact: true,
                onTap: () => controller.toggleMute(),
              ),
              _OscIconButton(
                icon: Icons.subtitles_rounded,
                tooltip: "Audio & Subtitles",
                compact: true,
                onTap: () => AudioSubtitleDialog.show(context),
              ),
              _OscIconButton(
                icon: Icons.tune_rounded,
                tooltip: "Video Equalizer & Controls",
                compact: true,
                active: _isEngineActive(controller),
                onTap: () => VideoControlsSheet.show(context),
              ),
            ],
            const SpeedMenu(),
            _MoreActionsButton(
              controller: controller,
              compact: true,
              includeMute: isUltraNarrow,
              includeSubtitles: isUltraNarrow,
              includeEqualizer: isUltraNarrow,
              includeOpenFile: true,
              includePrevNext: controller.playlist.length > 1,
              includeAlwaysOnTop: !_isMobile,
            ),
            _OscIconButton(
              icon: controller.isFullscreen
                  ? Icons.fullscreen_exit_rounded
                  : Icons.fullscreen_rounded,
              tooltip: "Fullscreen",
              compact: true,
              onTap: () => controller.toggleFullscreen(),
            ),
          ],
        ),
      ],
    );
  }
}

class _MoreActionsButton extends StatelessWidget {
  final FEPlayerController controller;
  final bool compact;
  final bool includeMute;
  final bool includeSubtitles;
  final bool includeEqualizer;
  final bool includeOpenFile;
  final bool includePrevNext;
  final bool includeAlwaysOnTop;

  const _MoreActionsButton({
    required this.controller,
    this.compact = false,
    required this.includeMute,
    required this.includeSubtitles,
    required this.includeEqualizer,
    required this.includeOpenFile,
    required this.includePrevNext,
    required this.includeAlwaysOnTop,
  });

  @override
  Widget build(BuildContext context) {
    final size = compact ? 28.0 : 34.0;
    return PopupMenuButton<String>(
      tooltip: "More Controls",
      offset: const Offset(0, -220),
      color: const Color(0xF20B1120),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.white.withOpacity(0.16)),
      ),
      onSelected: (val) {
        switch (val) {
          case 'prev':
            controller.playPrevious();
            break;
          case 'next':
            controller.playNext();
            break;
          case 'mute':
            controller.toggleMute();
            break;
          case 'sub':
            AudioSubtitleDialog.show(context);
            break;
          case 'eq':
            VideoControlsSheet.show(context);
            break;
          case 'shot':
            controller.takeScreenshot(includeSubtitles: true);
            break;
          case 'open':
            controller.openFile();
            break;
          case 'ontop':
            controller.toggleAlwaysOnTop();
            break;
        }
      },
      itemBuilder: (_) => [
        if (includePrevNext) ...[
          _item('prev', Icons.skip_previous_rounded, 'Previous (<)'),
          _item('next', Icons.skip_next_rounded, 'Next (>)'),
        ],
        if (includeMute)
          _item(
            'mute',
            controller.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            controller.isMuted ? 'Unmute (M)' : 'Mute (M)',
          ),
        if (includeSubtitles)
          _item('sub', Icons.subtitles_rounded, 'Audio & Subtitles...'),
        if (includeEqualizer)
          _item('eq', Icons.tune_rounded, 'Video Equalizer & Controls...'),
        _item('shot', Icons.camera_alt_rounded, 'Screenshot (S)'),
        if (includeOpenFile)
          _item('open', Icons.folder_open_rounded, 'Open Media File...'),
        if (includeAlwaysOnTop)
          _item(
            'ontop',
            Icons.push_pin_rounded,
            'Always On Top: ${controller.alwaysOnTop ? "ON" : "OFF"}',
            active: controller.alwaysOnTop,
          ),
      ],
      child: SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Icon(
            Icons.more_horiz_rounded,
            size: compact ? 17 : 19,
            color: Colors.white.withOpacity(0.86),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _item(String value, IconData icon, String label, {bool active = false}) {
    return PopupMenuItem<String>(
      value: value,
      height: 34,
      child: Row(
        children: [
          Icon(icon, size: 16, color: active ? AppTheme.neonCyan : Colors.white70),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: active ? AppTheme.neonCyan : Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayPauseButton extends StatefulWidget {
  final bool isPlaying;
  final VoidCallback onTap;
  final bool compact;

  const _PlayPauseButton({
    required this.isPlaying,
    required this.onTap,
    this.compact = false,
  });

  @override
  State<_PlayPauseButton> createState() => _PlayPauseButtonState();
}

class _PlayPauseButtonState extends State<_PlayPauseButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.compact ? 32.0 : 38.0;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: _isHovered
                  ? [AppTheme.neonCyan, AppTheme.electricBlue]
                  : [AppTheme.electricBlue, AppTheme.electricBlueDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(widget.compact ? 9 : 11),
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
              size: widget.compact ? 20 : 23,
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
  final bool compact;

  const _OscIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.compact = false,
  });

  @override
  State<_OscIconButton> createState() => _OscIconButtonState();
}

class _OscIconButtonState extends State<_OscIconButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.compact ? 28.0 : 34.0;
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
            width: size,
            height: size,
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
                size: widget.compact ? 17 : 19,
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
