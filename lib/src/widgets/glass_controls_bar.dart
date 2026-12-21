import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';
import 'timeline_scrubber.dart';
import 'volume_slider.dart';
import 'speed_menu.dart';
import 'sleep_timer_sheet.dart';
import 'audio_subtitle_dialog.dart';
import 'video_controls_sheet.dart';

class GlassControlsBar extends StatelessWidget {
  const GlassControlsBar({super.key});

  bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  Widget build(BuildContext context) {
    // Select only non-ticking toolbar state so video position updates never rebuild buttons/menus
    context.select<FEPlayerController, String>((c) =>
        '${c.isPlaying}|${c.isMuted}|${c.volume}|${c.playlist.length}|'
        '${c.abLoopA}|${c.abLoopB}|${c.alwaysOnTop}|${c.isFullscreen}|'
        '${c.sidebarVisible}|${c.loopMode}|${c.sleepTimerOption}|'
        '${c.sleepTimerRemaining?.inMinutes}|${c.playbackSpeed}|'
        '${c.videoBrightness}|${c.contrast}|${c.videoZoom}|'
        '${c.videoRotate}|${c.loopFile}');
    final controller = context.read<FEPlayerController>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isPortraitNarrow = w < 440;
        final isMedium = w >= 440 && w < 680;

        return Container(
          padding: EdgeInsets.fromLTRB(
            isPortraitNarrow ? 10 : (isMedium ? 12 : 16),
            isPortraitNarrow ? 10 : 12,
            isPortraitNarrow ? 10 : (isMedium ? 12 : 16),
            isPortraitNarrow ? 8 : 10,
          ),
          decoration: BoxDecoration(
            color: const Color(0xEB0B1120),
            borderRadius: BorderRadius.circular(isPortraitNarrow ? 15 : 18),
            border: Border.all(
              color: Colors.white.withOpacity(0.14),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.45),
                blurRadius: 20,
                offset: const Offset(0, 6),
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
                _buildPortraitToolbar(context, controller, w)
              else if (isMedium)
                _buildMediumToolbar(context, controller, w)
              else
                _buildExpandedToolbar(context, controller),
            ],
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
        const _CombinedTimeDisplay(fontSize: 12),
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
          icon: Icons.camera_alt_rounded,
          tooltip: "Screenshot (S)",
          onTap: () => controller.takeScreenshot(includeSubtitles: true),
        ),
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
        _MoreActionsButton(
          controller: controller,
          compact: false,
          hasActiveInside: _hasActiveMenuOptions(controller),
          includeMute: false,
          includeOpenFile: false,
          includeScreenshot: false,
          includePrevNext: false,
          includeAlwaysOnTop: false,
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

  bool _hasActiveMenuOptions(FEPlayerController controller) =>
      controller.sidebarVisible ||
      controller.loopMode != PlayerLoopMode.off ||
      controller.sleepTimerOption != SleepTimerOption.off ||
      (controller.playbackSpeed - 1.0).abs() > 0.01 ||
      _isEngineActive(controller);

  Widget _buildMediumToolbar(
    BuildContext context,
    FEPlayerController controller,
    double width,
  ) {
    final showPrevNext = controller.playlist.length > 1 && width >= 520;
    final showOpenBtn = width >= 490;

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
        const Expanded(
          child: _CombinedTimeDisplay(fontSize: 11.5, compact: true),
        ),
        if (controller.abLoopA != null) ...[
          _buildAbLoopBadge(controller),
          const SizedBox(width: 4),
        ],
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
          hasActiveInside: _hasActiveMenuOptions(controller),
          includeMute: false,
          includeOpenFile: !showOpenBtn,
          includeScreenshot: true,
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
    double width,
  ) {
    final isUltraNarrow = width < 300;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Time Row (never truncated on narrow portrait windows)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const _PositionTimeText(),
              if (controller.abLoopA != null) _buildAbLoopBadge(controller),
              const _RightTimeText(),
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
            if (!isUltraNarrow)
              _OscIconButton(
                icon: controller.isMuted || controller.volume == 0
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                tooltip: controller.isMuted ? "Unmute (M)" : "Mute (M)",
                compact: true,
                onTap: () => controller.toggleMute(),
              ),
            _MoreActionsButton(
              controller: controller,
              compact: true,
              hasActiveInside: _hasActiveMenuOptions(controller),
              includeMute: isUltraNarrow,
              includeOpenFile: true,
              includeScreenshot: true,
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
  final bool hasActiveInside;
  final bool includeMute;
  final bool includeOpenFile;
  final bool includeScreenshot;
  final bool includePrevNext;
  final bool includeAlwaysOnTop;

  const _MoreActionsButton({
    required this.controller,
    this.compact = false,
    required this.hasActiveInside,
    required this.includeMute,
    required this.includeOpenFile,
    required this.includeScreenshot,
    required this.includePrevNext,
    required this.includeAlwaysOnTop,
  });

  @override
  Widget build(BuildContext context) {
    final size = compact ? 28.0 : 34.0;
    final loopLabel = controller.loopMode == PlayerLoopMode.one
        ? 'Loop: Single (1)'
        : (controller.loopMode == PlayerLoopMode.all ? 'Loop: All' : 'Loop: Off');
    final sleepLabel = controller.sleepTimerRemaining != null
        ? 'Sleep Timer (${(controller.sleepTimerRemaining!.inSeconds / 60).ceil()}m)'
        : 'Sleep Timer';
    final eqActive = controller.videoBrightness != 0 ||
        controller.contrast != 0 ||
        controller.videoZoom != 0 ||
        controller.videoRotate != 0 ||
        controller.loopFile;

    return PopupMenuButton<String>(
      tooltip: "Menu & Controls",
      offset: const Offset(0, -12),
      constraints: const BoxConstraints(minWidth: 215, maxWidth: 245),
      popUpAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 120),
        reverseDuration: Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      color: const Color(0xF50B1120),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withOpacity(0.16)),
      ),
      onSelected: (val) {
        switch (val) {
          case 'queue':
            controller.toggleSidebar();
            break;
          case 'speed':
            SpeedMenu.show(context);
            break;
          case 'sub':
            AudioSubtitleDialog.show(context);
            break;
          case 'eq':
            VideoControlsSheet.show(context);
            break;
          case 'loop':
            controller.toggleLoopMode();
            final modeText = controller.loopMode == PlayerLoopMode.one
                ? 'Single (1)'
                : (controller.loopMode == PlayerLoopMode.all ? 'All' : 'Off');
            controller.showOsd('Repeat: $modeText', icon: Icons.repeat_rounded);
            break;
          case 'sleep':
            SleepTimerSheet.show(context);
            break;
          case 'prev':
            controller.playPrevious();
            break;
          case 'next':
            controller.playNext();
            break;
          case 'mute':
            controller.toggleMute();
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
        _item(
          'queue',
          controller.sidebarVisible ? Icons.menu_open_rounded : Icons.queue_music_rounded,
          'Playlist / Queue (${controller.playlist.length})',
          active: controller.sidebarVisible,
        ),
        _item(
          'speed',
          Icons.speed_rounded,
          'Speed: ${controller.playbackSpeed}x',
          active: (controller.playbackSpeed - 1.0).abs() > 0.01,
        ),
        _item('sub', Icons.subtitles_rounded, 'Audio & Subtitles...'),
        _item(
          'eq',
          Icons.tune_rounded,
          'Equalizer & Controls...',
          active: eqActive,
        ),
        _item(
          'loop',
          controller.loopMode == PlayerLoopMode.one
              ? Icons.repeat_one_rounded
              : Icons.repeat_rounded,
          loopLabel,
          active: controller.loopMode != PlayerLoopMode.off,
        ),
        _item(
          'sleep',
          Icons.bedtime_rounded,
          sleepLabel,
          active: controller.sleepTimerOption != SleepTimerOption.off,
        ),
        if (includePrevNext || includeMute || includeScreenshot || includeOpenFile || includeAlwaysOnTop)
          const PopupMenuDivider(height: 8),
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
        if (includeScreenshot)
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
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: hasActiveInside
              ? AppTheme.electricBlue.withOpacity(0.24)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: hasActiveInside
              ? Border.all(color: AppTheme.neonCyan.withOpacity(0.55), width: 1)
              : null,
        ),
        child: Center(
          child: Icon(
            Icons.more_horiz_rounded,
            size: compact ? 18 : 20,
            color: hasActiveInside ? AppTheme.neonCyan : Colors.white.withOpacity(0.9),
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
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? AppTheme.neonCyan : Colors.white,
                fontSize: 12,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CombinedTimeDisplay extends StatelessWidget {
  final double fontSize;
  final bool compact;

  const _CombinedTimeDisplay({required this.fontSize, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final pos = context.select<FEPlayerController, Duration>((c) => c.position);
    final dur = context.select<FEPlayerController, Duration>((c) => c.duration);
    final showRem = context.select<FEPlayerController, bool>((c) => c.showRemainingTime);
    final controller = context.read<FEPlayerController>();
    final remaining = dur - pos;
    final rightTime = showRem
        ? "-${controller.formatDuration(remaining.isNegative ? Duration.zero : remaining)}"
        : controller.formatDuration(dur);

    return Tooltip(
      message: "Click to toggle remaining time",
      child: InkWell(
        onTap: () => controller.toggleRemainingTime(),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 6, vertical: 4),
          child: Text(
            "${controller.formatDuration(pos)} / $rightTime",
            overflow: compact ? TextOverflow.ellipsis : null,
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              fontFamily: 'monospace',
              letterSpacing: compact ? 0.0 : 0.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _PositionTimeText extends StatelessWidget {
  const _PositionTimeText();

  @override
  Widget build(BuildContext context) {
    final pos = context.select<FEPlayerController, Duration>((c) => c.position);
    final controller = context.read<FEPlayerController>();
    return Text(
      controller.formatDuration(pos),
      style: const TextStyle(
        color: Colors.white70,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        fontFamily: 'monospace',
      ),
    );
  }
}

class _RightTimeText extends StatelessWidget {
  const _RightTimeText();

  @override
  Widget build(BuildContext context) {
    final pos = context.select<FEPlayerController, Duration>((c) => c.position);
    final dur = context.select<FEPlayerController, Duration>((c) => c.duration);
    final showRem = context.select<FEPlayerController, bool>((c) => c.showRemainingTime);
    final controller = context.read<FEPlayerController>();
    final remaining = dur - pos;
    final rightTime = showRem
        ? "-${controller.formatDuration(remaining.isNegative ? Duration.zero : remaining)}"
        : controller.formatDuration(dur);

    return InkWell(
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
    final size = widget.compact ? 30.0 : 36.0;
    final iconSize = widget.compact ? 22.0 : 26.0;
    return Tooltip(
      message: widget.isPlaying ? "Pause (Space)" : "Play (Space)",
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: AnimatedScale(
                scale: _isHovered ? 1.12 : 1.0,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.78, end: 1.0).animate(anim),
                      child: child,
                    ),
                  ),
                  child: Icon(
                    widget.isPlaying ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    key: ValueKey(widget.isPlaying),
                    color: _isHovered ? AppTheme.neonCyan : Colors.white,
                    size: iconSize,
                  ),
                ),
              ),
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
