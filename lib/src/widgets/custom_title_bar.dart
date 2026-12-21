import 'dart:ui';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';
import 'glass_card.dart';

class CustomTitleBar extends StatelessWidget {
  const CustomTitleBar({super.key});

  bool get _isWindowsOrLinux =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux);

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<FEPlayerController>();

    // Determine resolution / format badge
    String formatBadge = "HD";
    final ext = controller.fileName.split('.').last.toUpperCase();
    if (ext.isNotEmpty && ext.length <= 4 && ext != controller.fileName.toUpperCase()) {
      formatBadge = ext;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isCompact = w < 560;
        final isUltraCompact = w < 390;
        final gap = isUltraCompact ? 4.0 : (isCompact ? 6.0 : 8.0);

        return GlassCard(
          height: isUltraCompact ? 44 : (isCompact ? 48 : 52),
          borderRadius: BorderRadius.circular(isUltraCompact ? 14 : 18),
          borderWidth: 1.0,
          borderColor: Colors.white.withOpacity(0.18),
          color: const Color(0xD90B1120),
          padding: EdgeInsets.symmetric(
            horizontal: isUltraCompact ? 8 : (isCompact ? 10 : 14),
          ),
          child: Row(
            children: [
              // 1. Back to Library Button
              _WindowButton(
                icon: Icons.arrow_back_rounded,
                compact: isUltraCompact,
                onTap: () => controller.closePlayer(),
                tooltip: "Back to Library (Esc)",
              ),
              SizedBox(width: isUltraCompact ? 4 : (isCompact ? 6 : 12)),

              // 2. Sidebar / Playlist toggle button
              _WindowButton(
                icon: controller.sidebarVisible ? Icons.menu_open_rounded : Icons.menu_rounded,
                compact: isUltraCompact,
                onTap: () => controller.toggleSidebar(),
                tooltip: "Toggle Queue (Ctrl+L)",
              ),
              SizedBox(width: gap),

              // Drag Window Area on Desktop with FE Player Banner & Title
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onPanStart: (details) {
                    if (_isDesktop) {
                      windowManager.startDragging();
                    }
                  },
                  child: Row(
                    children: [
                      if (w >= 540) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.92),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Image.asset(
                            'assets/images/fe_player_banner.png',
                            height: 28,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 1,
                          height: 16,
                          color: Colors.white.withOpacity(0.22),
                        ),
                        const SizedBox(width: 10),
                      ] else if (w >= 340) ...[
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.92),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Image.asset(
                            'assets/icons/app_logo.png',
                            height: 18,
                            width: 18,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],

                      // Title & Resolution Tag
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                controller.fileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isUltraCompact ? 12 : 13,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            if (w >= 430) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  gradient: AppTheme.accentGradient,
                                  borderRadius: BorderRadius.circular(6),
                                  boxShadow: AppTheme.cyanGlow,
                                ),
                                child: Text(
                                  formatBadge,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // 3. Dynamic Ambient Audio Waveform Visualizer (wide layout only)
                      if (w >= 600) ...[
                        const SizedBox(width: 10),
                        _AudioVisualizerBar(isPlaying: controller.isPlaying),
                      ],
                    ],
                  ),
                ),
              ),

              SizedBox(width: gap),

              // 4 & 5. Loop Playback & Sleep Timer (inline on normal width, overflow menu on ultra-narrow)
              if (!isUltraCompact) ...[
                _WindowButton(
                  icon: controller.loopMode == PlayerLoopMode.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  isActive: controller.loopMode != PlayerLoopMode.off,
                  compact: isCompact,
                  onTap: () => _toggleLoopWithFeedback(context, controller),
                  tooltip: "Loop Playback",
                ),
                SizedBox(width: isCompact ? 4 : 6),
                _WindowButton(
                  icon: Icons.bedtime_rounded,
                  isActive: controller.sleepTimerOption != SleepTimerOption.off,
                  compact: isCompact,
                  badge: controller.sleepTimerRemaining != null
                      ? "${(controller.sleepTimerRemaining!.inSeconds / 60).ceil()}m"
                      : null,
                  onTap: () => _showSleepTimerDialog(context, controller),
                  tooltip: "Sleep Timer",
                ),
              ] else ...[
                _TitleMoreMenu(
                  controller: controller,
                  onToggleLoop: () => _toggleLoopWithFeedback(context, controller),
                  onOpenSleepTimer: () => _showSleepTimerDialog(context, controller),
                ),
              ],

              // 6. Windows & Linux Caption Controls ONLY (Hidden on macOS/Mobile)
              if (_isWindowsOrLinux) ...[
                SizedBox(width: gap),
                Container(width: 1, height: 16, color: Colors.white.withOpacity(0.25)),
                SizedBox(width: gap),
                _WindowButton(
                  icon: Icons.remove,
                  compact: isUltraCompact,
                  onTap: () => windowManager.minimize(),
                  tooltip: "Minimize",
                ),
                SizedBox(width: isUltraCompact ? 3 : 6),
                _WindowButton(
                  icon: Icons.crop_square_rounded,
                  compact: isUltraCompact,
                  onTap: () async {
                    if (await windowManager.isMaximized()) {
                      windowManager.unmaximize();
                    } else {
                      windowManager.maximize();
                    }
                  },
                  tooltip: "Maximize / Restore",
                ),
                SizedBox(width: isUltraCompact ? 3 : 6),
                _WindowButton(
                  icon: Icons.close_rounded,
                  compact: isUltraCompact,
                  onTap: () => windowManager.close(),
                  isClose: true,
                  tooltip: "Close",
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _toggleLoopWithFeedback(BuildContext context, FEPlayerController controller) {
    controller.toggleLoopMode();
    String modeText = "Loop Off";
    if (controller.loopMode == PlayerLoopMode.one) {
      modeText = "Loop Current Track (1)";
    } else if (controller.loopMode == PlayerLoopMode.all) {
      modeText = "Loop All";
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: const Color(0xFF0F172A),
        content: Text(
          "Repeat Mode: $modeText",
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  void _showSleepTimerDialog(BuildContext context, FEPlayerController controller) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xF20F172A),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.bedtime_rounded, color: AppTheme.neonCyan, size: 22),
                          SizedBox(width: 10),
                          Text(
                            "Sleep Timer",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      if (controller.sleepTimerOption != SleepTimerOption.off)
                        GestureDetector(
                          onTap: () {
                            controller.setSleepTimer(SleepTimerOption.off);
                            Navigator.pop(ctx);
                          },
                          child: const Text(
                            "Turn Off",
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Automatically pause and shut down playback after:",
                    style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8), fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _TimerPill(
                        label: "15 Minutes",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.min15,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.min15);
                          Navigator.pop(ctx);
                        },
                      ),
                      _TimerPill(
                        label: "30 Minutes",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.min30,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.min30);
                          Navigator.pop(ctx);
                        },
                      ),
                      _TimerPill(
                        label: "45 Minutes",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.min45,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.min45);
                          Navigator.pop(ctx);
                        },
                      ),
                      _TimerPill(
                        label: "60 Minutes",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.min60,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.min60);
                          Navigator.pop(ctx);
                        },
                      ),
                      _TimerPill(
                        label: "End of Track",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.endOfTrack,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.endOfTrack);
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AudioVisualizerBar extends StatefulWidget {
  final bool isPlaying;

  const _AudioVisualizerBar({required this.isPlaying});

  @override
  State<_AudioVisualizerBar> createState() => _AudioVisualizerBarState();
}

class _AudioVisualizerBarState extends State<_AudioVisualizerBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _AudioVisualizerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_anim.isAnimating) {
      _anim.repeat(reverse: true);
    } else if (!widget.isPlaying && _anim.isAnimating) {
      _anim.stop();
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
      builder: (context, _) {
        final val = widget.isPlaying ? _anim.value : 0.2;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _bar(10 + (val * 12)),
            const SizedBox(width: 3),
            _bar(6 + ((1 - val) * 14)),
            const SizedBox(width: 3),
            _bar(12 + (val * 8)),
            const SizedBox(width: 3),
            _bar(8 + ((1 - val) * 10)),
          ],
        );
      },
    );
  }

  Widget _bar(double height) {
    return Container(
      width: 3,
      height: height.clamp(4.0, 22.0),
      decoration: BoxDecoration(
        color: AppTheme.neonCyan,
        borderRadius: BorderRadius.circular(2),
        boxShadow: AppTheme.cyanGlow,
      ),
    );
  }
}

class _TimerPill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TimerPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected ? AppTheme.accentGradient : null,
          color: isSelected ? null : Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppTheme.neonCyan : Colors.white.withOpacity(0.2),
            width: 1.0,
          ),
          boxShadow: isSelected ? AppTheme.buttonGlow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFFE2E8F0),
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _TitleMoreMenu extends StatelessWidget {
  final FEPlayerController controller;
  final VoidCallback onToggleLoop;
  final VoidCallback onOpenSleepTimer;

  const _TitleMoreMenu({
    required this.controller,
    required this.onToggleLoop,
    required this.onOpenSleepTimer,
  });

  @override
  Widget build(BuildContext context) {
    final hasActive = controller.loopMode != PlayerLoopMode.off ||
        controller.sleepTimerOption != SleepTimerOption.off;
    final loopLabel = controller.loopMode == PlayerLoopMode.one
        ? 'Loop: Single (1)'
        : (controller.loopMode == PlayerLoopMode.all ? 'Loop: All' : 'Loop: Off');
    final sleepLabel = controller.sleepTimerRemaining != null
        ? 'Sleep Timer (${(controller.sleepTimerRemaining!.inSeconds / 60).ceil()}m)'
        : 'Sleep Timer';

    return PopupMenuButton<String>(
      tooltip: "Playback Options",
      color: const Color(0xF20B1120),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.white.withOpacity(0.16)),
      ),
      onSelected: (val) {
        if (val == 'loop') {
          onToggleLoop();
        } else if (val == 'sleep') {
          onOpenSleepTimer();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'loop',
          height: 36,
          child: Row(
            children: [
              Icon(
                controller.loopMode == PlayerLoopMode.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                size: 16,
                color: controller.loopMode != PlayerLoopMode.off
                    ? AppTheme.neonCyan
                    : Colors.white70,
              ),
              const SizedBox(width: 10),
              Text(loopLabel, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'sleep',
          height: 36,
          child: Row(
            children: [
              Icon(
                Icons.bedtime_rounded,
                size: 16,
                color: controller.sleepTimerOption != SleepTimerOption.off
                    ? AppTheme.neonCyan
                    : Colors.white70,
              ),
              const SizedBox(width: 10),
              Text(sleepLabel, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: hasActive
              ? const Color(0xFF00F2FE).withOpacity(0.25)
              : Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasActive
                ? const Color(0xFF00F2FE)
                : Colors.white.withOpacity(0.18),
            width: 1.0,
          ),
        ),
        child: Icon(
          Icons.more_horiz_rounded,
          size: 15,
          color: hasActive ? const Color(0xFF00F2FE) : Colors.white,
        ),
      ),
    );
  }
}

class _WindowButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isClose;
  final bool isActive;
  final bool compact;
  final String? badge;
  final String tooltip;

  const _WindowButton({
    required this.icon,
    required this.onTap,
    this.isClose = false,
    this.isActive = false,
    this.compact = false,
    this.badge,
    required this.tooltip,
  });

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 4 : 6,
              vertical: widget.compact ? 3 : 4,
            ),
            decoration: BoxDecoration(
              color: widget.isActive
                  ? const Color(0xFF00F2FE).withOpacity(0.25)
                  : (_isHovered
                      ? (widget.isClose
                          ? Colors.red.withOpacity(0.85)
                          : Colors.white.withOpacity(0.2))
                      : Colors.white.withOpacity(0.08)),
              borderRadius: BorderRadius.circular(widget.compact ? 8 : 10),
              border: Border.all(
                color: widget.isActive
                    ? const Color(0xFF00F2FE)
                    : (_isHovered
                        ? (widget.isClose
                            ? Colors.red.withOpacity(0.5)
                            : Colors.white.withOpacity(0.5))
                        : Colors.white.withOpacity(0.18)),
                width: 1.0,
              ),
              boxShadow: widget.isActive ? AppTheme.cyanGlow : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.icon,
                  size: widget.compact ? 15 : 17,
                  color: widget.isActive
                      ? const Color(0xFF00F2FE)
                      : Colors.white,
                ),
                if (widget.badge != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    widget.badge!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.neonCyan,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
