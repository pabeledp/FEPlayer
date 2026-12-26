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
    final fileName = context.select<FEPlayerController, String>((c) => c.fileName);
    final isPlaying = context.select<FEPlayerController, bool>((c) => c.isPlaying);
    final controller = context.read<FEPlayerController>();

    // Determine resolution / format badge
    String formatBadge = "HD";
    final ext = fileName.split('.').last.toUpperCase();
    if (ext.isNotEmpty && ext.length <= 4 && ext != fileName.toUpperCase()) {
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
          enableBlur: false,
          borderColor: Colors.white.withOpacity(0.18),
          color: const Color(0xEB0B1120),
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
                                fileName,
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
                        RepaintBoundary(
                          child: _AudioVisualizerBar(isPlaying: isPlaying),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Windows & Linux Caption Controls ONLY (Hidden on macOS/Mobile)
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
      ),
    );
  }
}

class _WindowButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isClose;
  final bool compact;
  final String tooltip;

  const _WindowButton({
    required this.icon,
    required this.onTap,
    this.isClose = false,
    this.compact = false,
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
              color: _isHovered
                  ? (widget.isClose
                      ? Colors.red.withOpacity(0.85)
                      : Colors.white.withOpacity(0.2))
                  : Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(widget.compact ? 8 : 10),
              border: Border.all(
                color: _isHovered
                    ? (widget.isClose
                        ? Colors.red.withOpacity(0.5)
                        : Colors.white.withOpacity(0.5))
                    : Colors.white.withOpacity(0.18),
                width: 1.0,
              ),
            ),
            child: Icon(
              widget.icon,
              size: widget.compact ? 15 : 17,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
