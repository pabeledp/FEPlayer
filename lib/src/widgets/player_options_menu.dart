import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';
import 'audio_subtitle_dialog.dart';
import 'sleep_timer_sheet.dart';
import 'speed_menu.dart';
import 'video_controls_sheet.dart';

/// Shared player options menu used identically by both the video right-click
/// context menu and the bottom controls 3-dots button.
class PlayerOptionsMenu {
  static const Color backgroundColor = Color(0xF50B1120);

  static const BoxConstraints constraints = BoxConstraints(
    minWidth: 225,
    maxWidth: 255,
  );

  static const AnimationStyle animationStyle = AnimationStyle(
    duration: Duration(milliseconds: 120),
    reverseDuration: Duration(milliseconds: 90),
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  static ShapeBorder get shape => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withOpacity(0.16)),
      );

  static bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  static List<PopupMenuEntry<String>> buildItems(FEPlayerController controller) {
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

    return [
      _item(
        'play',
        controller.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
        controller.isPlaying ? 'Pause (Space)' : 'Play (Space)',
      ),
      _item('open', Icons.folder_open_rounded, 'Open Media File...'),
      _item(
        'queue',
        controller.sidebarVisible ? Icons.menu_open_rounded : Icons.queue_music_rounded,
        'Playlist / Queue (${controller.playlist.length})',
        active: controller.sidebarVisible,
      ),
      if (controller.playlist.length > 1) ...[
        _item('prev', Icons.skip_previous_rounded, 'Previous (<)'),
        _item('next', Icons.skip_next_rounded, 'Next (>)'),
      ],
      const PopupMenuDivider(height: 8),
      _item(
        'speed',
        Icons.speed_rounded,
        'Speed: ${controller.playbackSpeed}x',
        active: (controller.playbackSpeed - 1.0).abs() > 0.01,
      ),
      _item('tracks', Icons.subtitles_rounded, 'Audio & Subtitles...'),
      _item(
        'engine',
        Icons.tune_rounded,
        'Equalizer & Controls...',
        active: eqActive,
      ),
      _item(
        'aspect',
        Icons.aspect_ratio_rounded,
        'Aspect Ratio: ${controller.aspectRatioLabel} (Shift+A)',
        active: controller.aspectRatioLabel != 'Auto',
      ),
      _item(
        'rotate',
        Icons.rotate_right_rounded,
        'Rotate 90° (${controller.videoRotate}°)',
        active: controller.videoRotate != 0,
      ),
      const PopupMenuDivider(height: 8),
      _item(
        'loop',
        controller.loopMode == PlayerLoopMode.one
            ? Icons.repeat_one_rounded
            : Icons.repeat_rounded,
        loopLabel,
        active: controller.loopMode != PlayerLoopMode.off,
      ),
      _item(
        'ab',
        Icons.repeat_on_rounded,
        controller.abLoopA == null ? 'Set A-B Loop (L)' : 'A-B Loop Active (L)',
        active: controller.abLoopA != null,
      ),
      _item(
        'sleep',
        Icons.bedtime_rounded,
        sleepLabel,
        active: controller.sleepTimerOption != SleepTimerOption.off,
      ),
      const PopupMenuDivider(height: 8),
      _item(
        'mute',
        controller.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
        controller.isMuted ? 'Unmute (M)' : 'Mute (M)',
        active: controller.isMuted,
      ),
      _item('shot', Icons.camera_alt_rounded, 'Take Screenshot (S)'),
      if (_isDesktop)
        _item(
          'ontop',
          Icons.push_pin_rounded,
          'Always On Top: ${controller.alwaysOnTop ? "ON" : "OFF"}',
          active: controller.alwaysOnTop,
        ),
      _item(
        'fs',
        controller.isFullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
        controller.isFullscreen ? 'Exit Fullscreen (F)' : 'Fullscreen (F)',
        active: controller.isFullscreen,
      ),
    ];
  }

  static void handleSelection(
    BuildContext context,
    FEPlayerController controller,
    String value,
  ) {
    switch (value) {
      case 'play':
        controller.togglePlayPause();
        break;
      case 'open':
        controller.openFile();
        break;
      case 'queue':
        controller.toggleSidebar();
        break;
      case 'prev':
        controller.playPrevious();
        break;
      case 'next':
        controller.playNext();
        break;
      case 'speed':
        SpeedMenu.show(context);
        break;
      case 'tracks':
        AudioSubtitleDialog.show(context);
        break;
      case 'engine':
        VideoControlsSheet.show(context);
        break;
      case 'aspect':
        controller.cycleAspectRatio();
        break;
      case 'rotate':
        controller.rotateVideo90();
        break;
      case 'loop':
        controller.toggleLoopMode();
        final modeText = controller.loopMode == PlayerLoopMode.one
            ? 'Single (1)'
            : (controller.loopMode == PlayerLoopMode.all ? 'All' : 'Off');
        controller.showOsd('Repeat: $modeText', icon: Icons.repeat_rounded);
        break;
      case 'ab':
        controller.toggleABLoop();
        break;
      case 'sleep':
        SleepTimerSheet.show(context);
        break;
      case 'mute':
        controller.toggleMute();
        break;
      case 'shot':
        controller.takeScreenshot(includeSubtitles: true);
        break;
      case 'ontop':
        controller.toggleAlwaysOnTop();
        break;
      case 'fs':
        controller.toggleFullscreen();
        break;
    }
  }

  static PopupMenuItem<String> _item(
    String value,
    IconData icon,
    String label, {
    bool active = false,
  }) {
    return PopupMenuItem<String>(
      value: value,
      height: 33,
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
