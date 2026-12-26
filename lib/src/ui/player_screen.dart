import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../controllers/player_controller.dart';
import '../widgets/custom_title_bar.dart';
import '../widgets/video_viewport.dart';
import '../widgets/glass_controls_bar.dart';
import '../widgets/glass_sidebar.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  FEPlayerController? _controller;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = context.read<FEPlayerController>();
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (!mounted) return false;
    final controller = _controller;
    if (controller == null || !controller.isPlayerActive) return false;

    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    controller.handleKeyEvent(event);
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controlsVisible = context.select<FEPlayerController, bool>((p) => p.controlsVisible);
    final isPlaying = context.select<FEPlayerController, bool>((p) => p.isPlaying);
    final sidebarVisible = context.select<FEPlayerController, bool>((p) => p.sidebarVisible);
    final controller = context.read<FEPlayerController>();

    return MouseRegion(
      cursor: controlsVisible || !isPlaying
          ? SystemMouseCursors.basic
          : SystemMouseCursors.none,
      onHover: (event) {
        if (event.delta.distanceSquared > 0.5) {
          controller.onUserInteraction();
        }
      },
      onExit: (_) {
        if (_isDesktop) {
          controller.onMouseExitScreen();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 520;
            final hPad = isNarrow ? 8.0 : 16.0;
            final vTopPad = isNarrow ? 6.0 : 8.0;
            final bottomOffset = isNarrow ? 10.0 : 16.0;

            return Stack(
              children: [
                // 1. Full Screen Video Surface (isolated in RepaintBoundary)
                const Positioned.fill(
                  child: RepaintBoundary(
                    child: VideoViewport(),
                  ),
                ),

                // Subtle Top Scrim for Title Bar Readability
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 110,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      opacity: controlsVisible ? 1.0 : 0.0,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xB3000000), Colors.transparent],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Subtle Bottom Scrim for OSC Readability
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 160,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      opacity: controlsVisible ? 1.0 : 0.0,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Color(0xCC000000), Colors.transparent],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 2. Custom Frameless Title Bar (Top - Snappy Slide & Fade)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    ignoring: !controlsVisible,
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 170),
                      curve: Curves.easeOutCubic,
                      offset: controlsVisible ? Offset.zero : const Offset(0, -1.4),
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 150),
                        curve: Curves.easeOutCubic,
                        opacity: controlsVisible ? 1.0 : 0.0,
                        child: SafeArea(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vTopPad),
                            child: TickerMode(
                              enabled: controlsVisible,
                              child: const RepaintBoundary(
                                child: CustomTitleBar(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Floating Dark Glass OSC Control Bar (Bottom - Snappy Slide & Fade)
                Positioned(
                  bottom: bottomOffset,
                  left: hPad,
                  right: hPad,
                  child: IgnorePointer(
                    ignoring: !controlsVisible,
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 170),
                      curve: Curves.easeOutCubic,
                      offset: controlsVisible ? Offset.zero : const Offset(0, 1.4),
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 150),
                        curve: Curves.easeOutCubic,
                        opacity: controlsVisible ? 1.0 : 0.0,
                        child: SafeArea(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1040),
                              child: TickerMode(
                                enabled: controlsVisible,
                                child: const RepaintBoundary(
                                  child: GlassControlsBar(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Futuristic Glass Sidebar (Playlist / Queue)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  top: isNarrow ? 56 : 64,
                  bottom: isNarrow ? 108 : 120,
                  left: sidebarVisible ? hPad : -340,
                  child: IgnorePointer(
                    ignoring: !sidebarVisible,
                    child: TickerMode(
                      enabled: sidebarVisible,
                      child: const RepaintBoundary(
                        child: GlassSidebar(),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
