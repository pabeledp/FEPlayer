import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';
import '../controllers/downloader_controller.dart';
import '../controllers/library_controller.dart';
import '../widgets/apple_nav_bar.dart';
import '../widgets/dynamic_island_toast.dart';
import 'home_screen.dart';
import 'downloader_screen.dart';
import 'settings_screen.dart';
import 'player_screen.dart';

class MainShell extends StatefulWidget {
  final bool startInPlayer;

  const MainShell({super.key, this.startInPlayer = false});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentTab = 0;
  late bool _lastPlayerActive;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  bool get _isWindowsOrLinux =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux);

  @override
  void initState() {
    super.initState();
    _lastPlayerActive = widget.startInPlayer;
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealWindow());
  }

  Future<void> _revealWindow() async {
    if (!_isDesktop) return;
    if (widget.startInPlayer && mounted) {
      final player = context.read<FEPlayerController>();
      if (!player.isAudioOnly) {
        // Wait for initial video auto-fit sizing and first decoded video frame so
        // the window opens directly at the video size with zero white flash.
        await player.waitForInitialAutoFit(
          timeout: const Duration(milliseconds: 1400),
        );
        try {
          await player.videoController.waitUntilFirstFrameRendered
              .timeout(const Duration(milliseconds: 900));
        } catch (_) {}
      }
      await SchedulerBinding.instance.endOfFrame;
    }
    await windowManager.show();
    await windowManager.focus();
  }

  void _syncDesktopWindowEffect(bool isPlayerActive) {
    if (!_isDesktop || _lastPlayerActive == isPlayerActive) return;
    _lastPlayerActive = isPlayerActive;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!isPlayerActive) {
        context.read<LibraryController>().ensureInitialized();
      }
      if (Platform.isWindows) {
        Window.setEffect(
          effect: isPlayerActive ? WindowEffect.solid : WindowEffect.acrylic,
          color: isPlayerActive ? Colors.black : const Color(0x33F8FAFC),
          dark: isPlayerActive,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPlayerActive = context.select<FEPlayerController, bool>((p) => p.isPlayerActive);
    final downloader = context.watch<DownloaderController>();
    _syncDesktopWindowEffect(isPlayerActive);

    return PopScope(
      canPop: !isPlayerActive,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final player = context.read<FEPlayerController>();
        if (player.isPlayerActive) {
          player.closePlayer();
        }
      },
      child: Scaffold(
        backgroundColor: isPlayerActive ? Colors.black : AppTheme.backgroundLight,
        body: isPlayerActive
            ? const PlayerScreen()
            : Stack(
                children: [
                  // Background Gradient Canvas
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFFF8FAFC),
                          Color(0xFFF1F5F9),
                          Color(0xFFE2E8F0),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),

                  // Main Tab Views
                  SafeArea(
                    child: Column(
                      children: [
                        // Windows & Linux Frameless Title Bar Caption Controls
                        if (_isWindowsOrLinux)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onPanStart: (_) => windowManager.startDragging(),
                                    child: const SizedBox(height: 28),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.remove, size: 16),
                                  onPressed: () => windowManager.minimize(),
                                  tooltip: "Minimize",
                                ),
                                IconButton(
                                  icon: const Icon(Icons.crop_square_rounded, size: 16),
                                  onPressed: () async {
                                    if (await windowManager.isMaximized()) {
                                      windowManager.unmaximize();
                                    } else {
                                      windowManager.maximize();
                                    }
                                  },
                                  tooltip: "Maximize",
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 16, color: Colors.red),
                                  onPressed: () => windowManager.close(),
                                  tooltip: "Close",
                                ),
                              ],
                            ),
                          ),

                        Expanded(
                          child: IndexedStack(
                            index: _currentTab,
                            children: [
                              HomeScreen(onOpenDownloader: () {
                                setState(() => _currentTab = 1);
                              }),
                              const DownloaderScreen(),
                              const SettingsScreen(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Floating Apple Bottom Frosted Navigation Bar (Clean 3 Tabs)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: AppleNavBar(
                      selectedIndex: _currentTab,
                      onTabSelected: (index) {
                        setState(() => _currentTab = index);
                      },
                    ),
                  ),

                  // Top Dynamic Island Capsule Notification (properly parented inside Stack)
                  Positioned(
                    top: 16,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: DynamicIslandToast(
                        message: downloader.toastMessage ?? '',
                        isVisible: downloader.showToast && downloader.toastMessage != null,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
