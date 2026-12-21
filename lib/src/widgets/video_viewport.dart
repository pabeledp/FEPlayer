import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';
import 'audio_subtitle_dialog.dart';
import 'glass_card.dart';
import 'video_controls_sheet.dart';

class VideoViewport extends StatefulWidget {
  const VideoViewport({super.key});

  @override
  State<VideoViewport> createState() => _VideoViewportState();
}

class _VideoViewportState extends State<VideoViewport> {
  // Gesture drag tracking
  double? _dragStartX;
  double? _dragStartY;
  bool _isHorizontalDrag = false;
  bool _isVerticalLeftDrag = false;
  bool _isVerticalRightDrag = false;
  DateTime? _lastDesktopTapAt;
  Timer? _desktopSingleTapTimer;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  @override
  void dispose() {
    _desktopSingleTapTimer?.cancel();
    super.dispose();
  }

  void _handleDesktopTap(FEPlayerController controller) {
    final now = DateTime.now();
    if (_lastDesktopTapAt != null &&
        now.difference(_lastDesktopTapAt!).inMilliseconds < 230) {
      _desktopSingleTapTimer?.cancel();
      _desktopSingleTapTimer = null;
      _lastDesktopTapAt = null;
      controller.toggleFullscreen();
      return;
    }

    _lastDesktopTapAt = now;
    _desktopSingleTapTimer?.cancel();
    _desktopSingleTapTimer = Timer(const Duration(milliseconds: 210), () {
      _desktopSingleTapTimer = null;
      _lastDesktopTapAt = null;
      if (mounted) {
        controller.togglePlayPause();
      }
    });
  }

  Future<void> _showPlayerContextMenu(
    BuildContext context,
    Offset globalPosition,
    FEPlayerController controller,
  ) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final selected = await showMenu<String>(
      context: context,
      color: const Color(0xF50B1120),
      popUpAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 120),
        reverseDuration: Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withOpacity(0.16)),
      ),
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        _menuItem('play', controller.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            controller.isPlaying ? 'Pause (Space)' : 'Play (Space)'),
        _menuItem('open', Icons.folder_open_rounded, 'Open Media File...'),
        const PopupMenuDivider(height: 8),
        _menuItem('tracks', Icons.subtitles_rounded, 'Audio & Subtitles...'),
        _menuItem('engine', Icons.tune_rounded, 'Video Equalizer & Controls...'),
        _menuItem('aspect', Icons.aspect_ratio_rounded, 'Aspect Ratio: ${controller.aspectRatioLabel} (Shift+A)'),
        _menuItem('rotate', Icons.rotate_right_rounded, 'Rotate 90° (${controller.videoRotate}°)'),
        const PopupMenuDivider(height: 8),
        _menuItem('ab', Icons.repeat_rounded, controller.abLoopA == null ? 'Set A-B Loop (L)' : 'A-B Loop Active (L)'),
        _menuItem('loop', Icons.loop_rounded, 'Loop File: ${controller.loopFile ? "ON" : "OFF"}'),
        _menuItem('shot', Icons.camera_alt_rounded, 'Take Screenshot (S)'),
        const PopupMenuDivider(height: 8),
        _menuItem('ontop', Icons.push_pin_rounded, 'Always On Top: ${controller.alwaysOnTop ? "ON" : "OFF"}'),
        _menuItem('fs', controller.isFullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
            controller.isFullscreen ? 'Exit Fullscreen (F)' : 'Fullscreen (F)'),
      ],
    );

    if (!context.mounted || selected == null) return;
    switch (selected) {
      case 'play':
        controller.togglePlayPause();
        break;
      case 'open':
        controller.openFile();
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
      case 'ab':
        controller.toggleABLoop();
        break;
      case 'loop':
        controller.toggleLoopFile();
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

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label) {
    return PopupMenuItem<String>(
      value: value,
      height: 36,
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppTheme.neonCyan),
          const SizedBox(width: 10),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Select only HUD/overlay flags so playback position ticks never rebuild VideoViewport
    context.select<FEPlayerController, String>((c) =>
        '${c.showPlayPauseOverlay}|${c.isOverlayPlayIcon}|'
        '${c.showSeekLeftFeedback}|${c.showSeekRightFeedback}|'
        '${c.isDraggingSeek}|${c.dragSeekTarget.inSeconds}|'
        '${c.showBrightnessHud}|${c.brightness}|'
        '${c.showVolumeHud}|${c.isMuted}|${c.volume}|'
        '${c.isHoldSpeedBoost}|${c.showOsdPill}|${c.osdMessage}');
    final controller = context.read<FEPlayerController>();
    final size = MediaQuery.of(context).size;

    return Listener(
      onPointerSignal: (pointerSignal) {
        if (pointerSignal is PointerScrollEvent) {
          final isUp = pointerSignal.scrollDelta.dy < 0;
          final ctrl = HardwareKeyboard.instance.isControlPressed;
          if (ctrl) {
            controller.adjustZoom(isUp ? 0.1 : -0.1);
          } else {
            controller.adjustVolume(isUp ? 0.05 : -0.05);
          }
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapDown: (details) {
          _showPlayerContextMenu(context, details.globalPosition, controller);
        },
        onLongPressStart: (_) {
          controller.startHoldSpeedBoost();
        },
        onLongPressEnd: (_) {
          controller.endHoldSpeedBoost();
        },
        onLongPressCancel: () {
          controller.endHoldSpeedBoost();
        },
        onTap: () {
          if (_isDesktop) {
            _handleDesktopTap(controller);
          } else {
            controller.toggleControlsVisibility();
          }
        },
        onDoubleTapDown: _isDesktop
            ? null
            : (details) {
                final screenWidth = size.width;
                final tapX = details.globalPosition.dx;

                if (tapX < screenWidth * 0.45) {
                  // Double Tap Left: -10s
                  controller.seekRelative(-10);
                } else if (tapX > screenWidth * 0.55) {
                  // Double Tap Right: +10s
                  controller.seekRelative(10);
                } else {
                  // Double Tap Center: Play / Pause
                  controller.togglePlayPause();
                }
              },
      onPanStart: (details) {
        _dragStartX = details.globalPosition.dx;
        _dragStartY = details.globalPosition.dy;
        _isHorizontalDrag = false;
        _isVerticalLeftDrag = false;
        _isVerticalRightDrag = false;
        controller.onUserInteraction();
      },
      onPanUpdate: (details) {
        if (_dragStartX == null || _dragStartY == null) return;

        final dx = details.globalPosition.dx - _dragStartX!;
        final dy = details.globalPosition.dy - _dragStartY!;

        // Decide gesture axis if not locked yet
        if (!_isHorizontalDrag && !_isVerticalLeftDrag && !_isVerticalRightDrag) {
          if (dx.abs() > 15 && dx.abs() > dy.abs()) {
            _isHorizontalDrag = true;
            controller.startHorizontalSeek(controller.position);
          } else if (dy.abs() > 15) {
            if (_dragStartX! < size.width * 0.5) {
              _isVerticalLeftDrag = true;
            } else {
              _isVerticalRightDrag = true;
            }
          }
        }

        if (_isHorizontalDrag) {
          // Horizontal Seek: 100px drag = ~20 seconds seek
          final deltaSeconds = (details.delta.dx / size.width) * 90.0;
          controller.updateHorizontalSeek(deltaSeconds);
        } else if (_isVerticalLeftDrag) {
          // Left side: Screen Brightness
          final deltaBrightness = -details.delta.dy / 250.0;
          controller.adjustBrightness(deltaBrightness);
        } else if (_isVerticalRightDrag) {
          // Right side: Audio Volume
          final deltaVolume = -details.delta.dy / 250.0;
          controller.adjustVolume(deltaVolume);
        }
      },
      onPanEnd: (details) {
        if (_isHorizontalDrag) {
          controller.endHorizontalSeek();
        }
        _dragStartX = null;
        _dragStartY = null;
        _isHorizontalDrag = false;
        _isVerticalLeftDrag = false;
        _isVerticalRightDrag = false;
        // Start 3.5s inactivity countdown after gesture completes
        controller.onUserInteraction();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Hardware-Accelerated Video Surface (isolated from HUD rebuilds)
          const _VideoSurface(),

          // 2. Play / Pause Center Flash Animation (shape-free smooth icon)
          Positioned.fill(
            child: IgnorePointer(
              child: _CenterPlayPauseOverlay(
                visible: controller.showPlayPauseOverlay,
                isPlay: controller.isOverlayPlayIcon,
              ),
            ),
          ),

          // 3. Double-Tap Seek Feedback Badges (-10s / +10s)
          if (controller.showSeekLeftFeedback)
            Positioned(
              left: 40,
              top: size.height * 0.4,
              child: _buildSeekFeedbackBadge(isLeft: true),
            ),
          if (controller.showSeekRightFeedback)
            Positioned(
              right: 40,
              top: size.height * 0.4,
              child: _buildSeekFeedbackBadge(isLeft: false),
            ),

          // 4. Horizontal Seek Scrubbing Preview Badge
          if (controller.isDraggingSeek)
            Center(
              child: GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                borderRadius: BorderRadius.circular(20),
                color: const Color(0xEB0F172A),
                borderColor: AppTheme.neonCyan.withOpacity(0.5),
                shadows: AppTheme.cyanGlow,
                enableBlur: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.fast_forward_rounded, color: AppTheme.neonCyan, size: 24),
                    const SizedBox(height: 6),
                    Text(
                      "${controller.formatDuration(controller.dragSeekTarget)} / ${controller.formatDuration(controller.duration)}",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'monospace',
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 5. Left Vertical Screen Brightness Slider HUD
          if (controller.showBrightnessHud)
            Positioned(
              left: 20,
              top: size.height * 0.28,
              bottom: size.height * 0.28,
              child: IgnorePointer(
                child: _buildVerticalSliderHud(
                  icon: Icons.brightness_6_rounded,
                  value: controller.brightness,
                  label: controller.brightnessLabel,
                ),
              ),
            ),

          // 6. Right Vertical Audio Volume Slider HUD
          if (controller.showVolumeHud)
            Positioned(
              right: 20,
              top: size.height * 0.28,
              bottom: size.height * 0.28,
              child: IgnorePointer(
                child: _buildVerticalSliderHud(
                  icon: controller.isMuted
                      ? Icons.volume_off_rounded
                      : (controller.volume > 0.5
                          ? Icons.volume_up_rounded
                          : Icons.volume_down_rounded),
                  value: controller.isMuted
                      ? 0.0
                      : (controller.volume / FEPlayerController.maxVolume).clamp(0.0, 1.0),
                  label: controller.isMuted
                      ? "Muted"
                      : "${(controller.volume * 100).round()}%",
                ),
              ),
            ),

          // 7. Top-Center 2x Hold-Speed Boost Pill
          if (controller.isHoldSpeedBoost)
            Positioned(
              top: 72,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    borderRadius: BorderRadius.circular(24),
                    color: const Color(0xEB0B1120),
                    borderColor: AppTheme.neonCyan.withOpacity(0.65),
                    shadows: AppTheme.cyanGlow,
                    enableBlur: false,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "2x",
                          style: TextStyle(
                            color: AppTheme.neonCyan,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'monospace',
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.fast_forward_rounded, color: Colors.white, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // 8. Top-Center FE Player Glassmorphism OSD Pill (for video engine actions)
          if (controller.showOsdPill && controller.osdMessage.isNotEmpty)
            Positioned(
              top: controller.isHoldSpeedBoost ? 118 : 72,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    borderRadius: BorderRadius.circular(24),
                    color: const Color(0xEB0F172A),
                    borderColor: AppTheme.neonCyan.withOpacity(0.45),
                    shadows: AppTheme.cyanGlow,
                    enableBlur: false,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(controller.osdIcon, color: AppTheme.neonCyan, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          controller.osdMessage,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
    );
  }

  Widget _buildSeekFeedbackBadge({required bool isLeft}) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      borderRadius: BorderRadius.circular(24),
      color: const Color(0xCC0B1120),
      borderColor: AppTheme.neonCyan.withOpacity(0.4),
      shadows: AppTheme.cyanGlow,
      enableBlur: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLeft ? Icons.replay_10_rounded : Icons.forward_10_rounded,
            color: AppTheme.neonCyan,
            size: 36,
          ),
          const SizedBox(height: 4),
          Text(
            isLeft ? "-10 sec" : "+10 sec",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalSliderHud({
    required IconData icon,
    required double value,
    required String label,
  }) {
    return Container(
      width: 44,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xEB0F172A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.25), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 16,
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: AppTheme.neonCyan, size: 18),
          const SizedBox(height: 10),
          // Vertical Liquid Bar
          Expanded(
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  width: 6,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                FractionallySizedBox(
                  heightFactor: value.clamp(0.0, 1.0),
                  child: Container(
                    width: 6,
                    decoration: BoxDecoration(
                      gradient: AppTheme.accentGradient,
                      borderRadius: BorderRadius.circular(3),
                      boxShadow: AppTheme.cyanGlow,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _CenterPlayPauseOverlay extends StatefulWidget {
  final bool visible;
  final bool isPlay;

  const _CenterPlayPauseOverlay({
    required this.visible,
    required this.isPlay,
  });

  @override
  State<_CenterPlayPauseOverlay> createState() => _CenterPlayPauseOverlayState();
}

class _CenterPlayPauseOverlayState extends State<_CenterPlayPauseOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _opacity = CurvedAnimation(
      parent: _anim,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _scale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    if (widget.visible) {
      _anim.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _CenterPlayPauseOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && (!oldWidget.visible || widget.isPlay != oldWidget.isPlay)) {
      _anim.forward(from: 0.0);
    } else if (!widget.visible && oldWidget.visible) {
      _anim.reverse();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        if (_anim.value == 0.0 && !widget.visible) {
          return const SizedBox.shrink();
        }
        return Opacity(
          opacity: _opacity.value,
          child: Transform.scale(
            scale: _scale.value,
            child: child,
          ),
        );
      },
      child: Center(
        child: Icon(
          widget.isPlay ? Icons.play_arrow_rounded : Icons.pause_rounded,
          color: Colors.white,
          size: 62,
          shadows: const [
            Shadow(
              color: Color(0x99000000),
              blurRadius: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoSurface extends StatelessWidget {
  const _VideoSurface();

  @override
  Widget build(BuildContext context) {
    final videoController = context.read<FEPlayerController>().videoController;
    return RepaintBoundary(
      child: Container(
        color: Colors.black,
        child: Center(
          child: Video(
            controller: videoController,
            controls: NoVideoControls,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}
