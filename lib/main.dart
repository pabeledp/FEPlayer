import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'src/constants/app_theme.dart';
import 'src/controllers/player_controller.dart';
import 'src/controllers/downloader_controller.dart';
import 'src/controllers/library_controller.dart';
import 'src/controllers/fe_audio_handler.dart';
import 'src/ui/main_shell.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize FE Player hardware video engine
  MediaKit.ensureInitialized();

  final String? initialMediaPath =
      (args.isNotEmpty && File(args.first).existsSync()) ? args.first : null;

  // Desktop Window Configuration
  if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
    await Window.initialize();
    await windowManager.ensureInitialized();

    if (Platform.isWindows) {
      await Window.setEffect(
        effect: initialMediaPath != null
            ? WindowEffect.solid
            : WindowEffect.acrylic,
        color: initialMediaPath != null
            ? Colors.black
            : const Color(0x33F8FAFC),
        dark: initialMediaPath != null,
      );
    } else if (Platform.isMacOS) {
      await Window.setEffect(
        effect: WindowEffect.hudWindow,
        dark: initialMediaPath != null,
      );
    }

    const WindowOptions windowOptions = WindowOptions(
      size: Size(1180, 750),
      minimumSize: Size(260, 220),
      center: true,
      backgroundColor: Colors.black,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden,
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {});

    // Re-apply solid black effect after TitleBarStyle.hidden so DWM/backing stays black on player launch
    if (Platform.isWindows) {
      await Window.setEffect(
        effect: initialMediaPath != null
            ? WindowEffect.solid
            : WindowEffect.acrylic,
        color: initialMediaPath != null
            ? Colors.black
            : const Color(0x33F8FAFC),
        dark: initialMediaPath != null,
      );
    }
  }

  // Initialize AudioService for Lockscreen & Notification Center Controls
  FEAudioHandler? audioHandler;
  try {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      audioHandler = await AudioService.init(
        builder: () => FEAudioHandler(),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.example.fe_player.channel.audio',
          androidNotificationChannelName: 'FE Player Playback',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );
    }
  } catch (e) {
    debugPrint("AudioService initialization: $e");
  }

  // Defer disk scanning when launching directly into a video so playback starts immediately
  final libraryController = LibraryController(autoScan: initialMediaPath == null);
  final downloaderController = DownloaderController();
  final playerController = FEPlayerController(audioHandler: audioHandler);

  // Wire download completion into Library
  downloaderController.onDownloadComplete = (filePath, title) {
    libraryController.addDownloadedMedia(filePath, title);
  };

  // Start opening initial file if launched via double-click / "Open With"
  if (initialMediaPath != null) {
    final fileName = initialMediaPath.split(Platform.pathSeparator).last;
    playerController.loadMedia(initialMediaPath, name: fileName);
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: playerController),
        ChangeNotifierProvider.value(value: libraryController),
        ChangeNotifierProvider.value(value: downloaderController),
      ],
      child: FEPlayerApp(startInPlayer: initialMediaPath != null),
    ),
  );
}

class FEPlayerApp extends StatelessWidget {
  final bool startInPlayer;

  const FEPlayerApp({super.key, this.startInPlayer = false});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FE Player - Multimedia Organizer',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      color: startInPlayer ? Colors.black : AppTheme.backgroundLight,
      home: MainShell(startInPlayer: startInPlayer),
    );
  }
}
