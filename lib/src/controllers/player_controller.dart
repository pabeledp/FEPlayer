import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:window_manager/window_manager.dart';
import '../constants/media_formats.dart';
import 'fe_audio_handler.dart';

enum PlayerLoopMode {
  off,
  one,
  all,
}

enum SleepTimerOption {
  off,
  min15,
  min30,
  min45,
  min60,
  endOfTrack,
}

class PlaylistItem {
  final String title;
  final String pathOrUrl;
  final bool isNetwork;

  PlaylistItem({
    required this.title,
    required this.pathOrUrl,
    this.isNetwork = false,
  });
}

class FEPlayerController extends ChangeNotifier {
  late final Player player;
  late final VideoController videoController;
  FEAudioHandler? audioHandler;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  NativePlayer? get _nativePlayer {
    if (kIsWeb) return null;
    final platform = player.platform;
    if (platform is NativePlayer) return platform;
    return null;
  }

  // Playback State
  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  Duration _position = Duration.zero;
  Duration get position => _position;

  Duration _duration = Duration.zero;
  Duration get duration => _duration;

  Duration _buffer = Duration.zero;
  Duration get buffer => _buffer;

  // Audio Volume (0.0 - 1.5, supporting up to 150% boost)
  static const double maxVolume = 1.5;
  double _volume = 1.0;
  double get volume => _volume;
  double _volumeBeforeMute = 1.0;

  bool _isMuted = false;
  bool get isMuted => _isMuted;

  // Brightness
  // Mobile: screen brightness (0.05 - 1.0)
  // Desktop: hardware video brightness (-100 to +100, default 0)
  double _mobileBrightness = 0.6;
  int _videoBrightness = 0;
  int get videoBrightness => _videoBrightness;

  /// Normalized 0.0 - 1.0 value for the vertical Brightness HUD slider.
  double get brightness =>
      _isDesktop ? ((_videoBrightness + 100) / 200.0).clamp(0.0, 1.0) : _mobileBrightness;

  String get brightnessLabel => _isDesktop
      ? (_videoBrightness > 0 ? "+$_videoBrightness" : "$_videoBrightness")
      : "${(_mobileBrightness * 100).round()}%";

  bool _showBrightnessHud = false;
  bool get showBrightnessHud => _showBrightnessHud;
  Timer? _brightnessHudTimer;

  // Video Equalizer (-100 to +100)
  int _contrast = 0;
  int get contrast => _contrast;
  int _gamma = 0;
  int get gamma => _gamma;
  int _saturation = 0;
  int get saturation => _saturation;

  // Geometry & Video Processing State
  double _videoZoom = 0.0;
  double get videoZoom => _videoZoom;
  double _videoPanX = 0.0;
  double _videoPanY = 0.0;
  int _videoRotate = 0;
  int get videoRotate => _videoRotate;

  static const List<String> _aspectRatios = ['no', '16:9', '4:3', '2.35:1', '16:10'];
  int _aspectRatioIndex = 0;
  String get aspectRatioLabel =>
      _aspectRatioIndex == 0 ? 'Auto' : _aspectRatios[_aspectRatioIndex];

  String _hwdecMode = 'auto-safe';
  bool _userPinnedHwdec = false;
  bool get hwdecEnabled => _hwdecMode != 'no';
  String get hwdecLabel {
    switch (_hwdecMode) {
      case 'no':
        return 'OFF';
      case 'auto-copy':
        return 'COPY';
      default:
        return 'AUTO';
    }
  }
  bool _isAudioOnly = false;
  bool get isAudioOnly => _isAudioOnly;
  bool _deinterlaceEnabled = false;
  bool get deinterlaceEnabled => _deinterlaceEnabled;
  bool _debandEnabled = false;
  bool get debandEnabled => _debandEnabled;
  bool _alwaysOnTop = false;
  bool get alwaysOnTop => _alwaysOnTop;
  bool _loopFile = false;
  bool get loopFile => _loopFile;
  bool _subVisible = true;
  bool get subVisible => _subVisible;
  double _subDelay = 0.0;
  double get subDelay => _subDelay;
  double _subScale = 1.0;
  double get subScale => _subScale;
  double _audioDelay = 0.0;
  double get audioDelay => _audioDelay;

  // A-B Loop State
  Duration? _abLoopA;
  Duration? _abLoopB;
  Duration? get abLoopA => _abLoopA;
  Duration? get abLoopB => _abLoopB;

  // OSC: Toggle remaining time (-MM:SS) vs total duration
  bool _showRemainingTime = false;
  bool get showRemainingTime => _showRemainingTime;

  void toggleRemainingTime() {
    _showRemainingTime = !_showRemainingTime;
    notifyListeners();
  }

  double _playbackSpeed = 1.0;
  double get playbackSpeed => _playbackSpeed;

  // Click/Press & Hold 2x Speed Boost
  bool _isHoldSpeedBoost = false;
  bool get isHoldSpeedBoost => _isHoldSpeedBoost;
  double _speedBeforeHold = 1.0;

  String _fileName = "No File Loaded";
  String get fileName => _fileName;

  bool _isFullscreen = false;
  bool get isFullscreen => _isFullscreen;

  // Orientation State (Portrait vs Landscape)
  bool _isLandscape = false;
  bool get isLandscape => _isLandscape;

  // Background Audio Playback Mode
  bool _isBackgroundPlaybackEnabled = true;
  bool get isBackgroundPlaybackEnabled => _isBackgroundPlaybackEnabled;

  // Loop Playback Mode
  PlayerLoopMode _loopMode = PlayerLoopMode.off;
  PlayerLoopMode get loopMode => _loopMode;

  // Sleep Timer System
  SleepTimerOption _sleepTimerOption = SleepTimerOption.off;
  SleepTimerOption get sleepTimerOption => _sleepTimerOption;

  Duration? _sleepTimerRemaining;
  Duration? get sleepTimerRemaining => _sleepTimerRemaining;
  Timer? _sleepCountdownTimer;

  // Active Player View Visibility (Overlay vs Home Library)
  bool _isPlayerActive = false;
  bool get isPlayerActive => _isPlayerActive;
  bool get isInitialized => true;

  // Auto-hide Controls State (3.5s inactivity timeout)
  bool _controlsVisible = true;
  bool get controlsVisible => _controlsVisible;
  Timer? _hideControlsTimer;

  // Side Drawer (Playlist / Queue)
  bool _sidebarVisible = false;
  bool get sidebarVisible => _sidebarVisible;

  // Audio & Subtitle Tracks (Dual-language support)
  Tracks _tracks = const Tracks();
  Tracks get tracks => _tracks;

  AudioTrack _selectedAudioTrack = AudioTrack.auto();
  AudioTrack get selectedAudioTrack => _selectedAudioTrack;

  SubtitleTrack _selectedSubtitleTrack = SubtitleTrack.auto();
  SubtitleTrack get selectedSubtitleTrack => _selectedSubtitleTrack;

  // Playlist & Queue
  final List<PlaylistItem> _playlist = [];
  List<PlaylistItem> get playlist => _playlist;
  int _currentPlaylistIndex = -1;
  int get currentPlaylistIndex => _currentPlaylistIndex;

  // Visual Gesture Overlays (Double Tap -10s / +10s)
  bool _showPlayPauseOverlay = false;
  bool get showPlayPauseOverlay => _showPlayPauseOverlay;
  bool _isOverlayPlayIcon = false;
  bool get isOverlayPlayIcon => _isOverlayPlayIcon;
  Timer? _overlayTimer;

  bool _showVolumeHud = false;
  bool get showVolumeHud => _showVolumeHud;
  Timer? _volumeHudTimer;

  bool _showSeekLeftFeedback = false;
  bool get showSeekLeftFeedback => _showSeekLeftFeedback;
  Timer? _seekLeftTimer;

  bool _showSeekRightFeedback = false;
  bool get showSeekRightFeedback => _showSeekRightFeedback;
  Timer? _seekRightTimer;

  // FE Player Glassmorphism OSD Feedback Pill (for all video engine actions)
  String _osdMessage = '';
  String get osdMessage => _osdMessage;
  IconData _osdIcon = Icons.tune_rounded;
  IconData get osdIcon => _osdIcon;
  bool _showOsdPill = false;
  bool get showOsdPill => _showOsdPill;
  Timer? _osdTimer;

  // Horizontal Drag Seeking State
  bool _isDraggingSeek = false;
  bool get isDraggingSeek => _isDraggingSeek;
  Duration _dragSeekTarget = Duration.zero;
  Duration get dragSeekTarget => _dragSeekTarget;

  // Desktop Auto-Fit Window Sizing State
  Rect? _prePlayerBounds;
  bool _hasAutoResizedForPlayer = false;
  int _mediaLoadGeneration = 0;
  bool _awaitingAutoFit = false;
  double? _lastFittedAspect;
  int _lastFittedGeneration = -1;
  DateTime? _mediaOpenedAt;
  VoidCallback? _videoRectListener;
  StreamSubscription<VideoParams>? _videoParamsSub;
  Future<void> _windowResizeQueue = Future.value();
  Completer<void>? _initialAutoFitCompleter;
  double? _nativeVideoWidth;
  double? _nativeVideoHeight;
  (int, int)? _lastAppliedSurfaceSize;

  /// Waits briefly for the initial video window auto-fit to finish on cold launch.
  Future<void> waitForInitialAutoFit({
    Duration timeout = const Duration(milliseconds: 600),
  }) async {
    if (_hasAutoResizedForPlayer) return;
    _initialAutoFitCompleter ??= Completer<void>();
    try {
      await _initialAutoFitCompleter!.future.timeout(timeout);
    } catch (_) {}
  }

  FEPlayerController({this.audioHandler}) {
    _initPlayer();
    _initBrightnessAndVolume();
    _initAudioSession();
  }

  Future<void> _initAudioSession() async {
    try {
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        final session = await AudioSession.instance;
        await session.configure(const AudioSessionConfiguration.music());
      }
    } catch (e) {
      debugPrint("AudioSession init error: $e");
    }
  }

  void _initPlayer() {
    player = Player(
      configuration: const PlayerConfiguration(
        bufferSize: 48 * 1024 * 1024,
        pitch: true,
        title: 'FE Player',
      ),
    );
    videoController = VideoController(
      player,
      configuration: const VideoControllerConfiguration(
        enableHardwareAcceleration: true,
        hwdec: 'auto-safe',
      ),
    );

    // Apply full native video engine configuration immediately and after VideoController attaches
    _configureVideoEngine();
    unawaited(
      videoController.platform.future.then((_) => _configureVideoEngine()).catchError((_) {}),
    );

    // Setup OS Lockscreen / Notification Control Callbacks
    if (audioHandler != null) {
      audioHandler!.onPlayAction = () => togglePlayPause();
      audioHandler!.onPauseAction = () => togglePlayPause();
      audioHandler!.onSeekAction = (pos) => seek(pos);
      audioHandler!.onStopAction = () => closePlayer();
    }

    // Listen to player state streams
    player.stream.playing.listen((playing) {
      _isPlaying = playing;
      if (playing) {
        _startHideControlsTimer();
      } else {
        _controlsVisible = true;
        _cancelHideControlsTimer();
      }
      _syncAudioServiceNotification();
      notifyListeners();
    });

    var lastPosNotify = DateTime.fromMillisecondsSinceEpoch(0);
    player.stream.position.listen((pos) {
      _position = pos;
      // Enforce A-B loop if both A and B are set
      if (_abLoopA != null && _abLoopB != null && pos >= _abLoopB!) {
        player.seek(_abLoopA!);
      }
      // Skip UI rebuilds while watching with hidden controls so low-end CPUs stay 100% dedicated to playback
      if (!_controlsVisible && audioHandler == null) {
        return;
      }
      final now = DateTime.now();
      if (now.difference(lastPosNotify).inMilliseconds >= 220) {
        lastPosNotify = now;
        if (audioHandler != null) {
          _syncAudioServiceNotification();
        }
        notifyListeners();
      }
    });

    player.stream.duration.listen((dur) {
      _duration = dur;
      _syncAudioServiceNotification();
      notifyListeners();
    });

    player.stream.buffer.listen((buf) {
      _buffer = buf;
      notifyListeners();
    });

    player.stream.completed.listen((completed) {
      if (completed) {
        _handleMediaCompleted();
      }
    });

    player.stream.tracks.listen((tracks) {
      _tracks = tracks;
      _selectedAudioTrack = player.state.track.audio;
      _selectedSubtitleTrack = player.state.track.subtitle;
      final realVideoTracks = tracks.video.where((v) => v.id != 'auto' && v.id != 'no').toList();
      final realAudioTracks = tracks.audio.where((a) => a.id != 'auto' && a.id != 'no').toList();
      if (realVideoTracks.isEmpty && realAudioTracks.isNotEmpty) {
        _isAudioOnly = true;
        if (_initialAutoFitCompleter != null && !_initialAutoFitCompleter!.isCompleted) {
          _initialAutoFitCompleter!.complete();
        }
      } else if (realVideoTracks.isNotEmpty) {
        _isAudioOnly = false;
      }
      notifyListeners();
    });

    player.stream.rate.listen((rate) {
      _playbackSpeed = rate;
      notifyListeners();
    });

    player.stream.completed.listen((completed) {
      if (completed && !_loopFile && _currentPlaylistIndex >= 0 &&
          _currentPlaylistIndex + 1 < _playlist.length) {
        playNext();
      }
    });

    // Listen to native video output dimensions to auto-fit desktop window
    _videoRectListener = () {
      final rect = videoController.rect.value;
      if (rect != null && rect.width > 0 && rect.height > 0) {
        _onVideoDimensionsAvailable(rect.width, rect.height);
      }
    };
    videoController.rect.addListener(_videoRectListener!);

    _videoParamsSub = player.stream.videoParams.listen((params) {
      final pw = (params.dw != null && params.dw! > 0)
          ? params.dw!.toDouble()
          : (params.w ?? 0).toDouble();
      final ph = (params.dh != null && params.dh! > 0)
          ? params.dh!.toDouble()
          : (params.h ?? 0).toDouble();
      if (pw > 0 && ph > 0) {
        final rot = (params.rotate ?? 0) % 360;
        final isRotated = rot == 90 || rot == 270;
        _nativeVideoWidth ??= isRotated ? ph : pw;
        _nativeVideoHeight ??= isRotated ? pw : ph;
        // Re-sync after media_kit's internal videoParams handler finishes
        unawaited(
          Future.delayed(const Duration(milliseconds: 120), () {
            if (mountedSafe()) {
              _syncOptimalVideoSurfaceSize();
            }
          }),
        );
      }
      // Prefer videoController.rect when available as it already includes SAR & rotation.
      final rect = videoController.rect.value;
      if (rect != null && rect.width > 0 && rect.height > 0) {
        _onVideoDimensionsAvailable(rect.width, rect.height);
        return;
      }
      if (pw > 0 && ph > 0) {
        final rot = (params.rotate ?? 0) % 360;
        final isRotated = rot == 90 || rot == 270;
        final aspect = (params.aspect != null && params.aspect! > 0)
            ? (isRotated ? 1.0 / params.aspect! : params.aspect!)
            : (isRotated ? ph / pw : pw / ph);
        _onVideoAspectAvailable(aspect);
      }
    });
  }

  bool mountedSafe() => _isPlayerActive;

  void _onVideoDimensionsAvailable(double width, double height) {
    if (width <= 0 || height <= 0) return;
    _nativeVideoWidth ??= width;
    _nativeVideoHeight ??= height;
    _syncOptimalVideoSurfaceSize();
    _onVideoAspectAvailable(width / height);
  }

  void _syncOptimalVideoSurfaceSize() {
    if (!_isDesktop || !_isPlayerActive) return;
    final nativeW = _nativeVideoWidth;
    final nativeH = _nativeVideoHeight;
    if (nativeW == null || nativeH == null || nativeW <= 0 || nativeH <= 0) return;

    // When zoomed in, allow full native video resolution for sharp detail.
    if (_videoZoom > 0.05) {
      if (_lastAppliedSurfaceSize != null) {
        _lastAppliedSurfaceSize = null;
        unawaited(videoController.setSize());
      }
      return;
    }

    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return;
    final displaySize = views.first.display.size;
    final maxW = math.min(displaySize.width > 0 ? displaySize.width : 1920.0, 2560.0);
    final maxH = math.min(displaySize.height > 0 ? displaySize.height : 1080.0, 1440.0);

    if (nativeW <= maxW && nativeH <= maxH) {
      if (_lastAppliedSurfaceSize != null) {
        _lastAppliedSurfaceSize = null;
        unawaited(videoController.setSize());
      }
      return;
    }

    final scale = math.min(maxW / nativeW, maxH / nativeH);
    var targetW = math.max(2, ((nativeW * scale).round() ~/ 2) * 2);
    final targetH = math.max(2, ((nativeH * scale).round() ~/ 2) * 2);
    final currentRect = videoController.rect.value;
    final needsReapply = currentRect != null &&
        (currentRect.width > maxW + 2 || currentRect.height > maxH + 2);
    if (!needsReapply && _lastAppliedSurfaceSize == (targetW, targetH)) {
      return;
    }
    // Bypass media_kit's cached width check if its internal listener reverted to native 4K.
    if (needsReapply && _lastAppliedSurfaceSize?.$1 == targetW && targetW > 4) {
      targetW -= 2;
    }
    _lastAppliedSurfaceSize = (targetW, targetH);
    unawaited(videoController.setSize(width: targetW, height: targetH));
  }

  void _onVideoAspectAvailable(double aspect) {
    if (!_isDesktop || !_isPlayerActive || _isFullscreen) return;
    if (aspect <= 0 || !aspect.isFinite) return;

    // Respect explicit aspect-ratio override if set by user.
    final effectiveAspect = _overrideAspectRatio() ?? aspect;
    final gen = _mediaLoadGeneration;
    final withinInitialWindow = _mediaOpenedAt != null &&
        DateTime.now().difference(_mediaOpenedAt!).inMilliseconds <= 1500;
    final aspectChangedSignificantly = _lastFittedAspect == null ||
        (effectiveAspect - _lastFittedAspect!).abs() > 0.02;

    if (_awaitingAutoFit ||
        (withinInitialWindow &&
            _lastFittedGeneration == gen &&
            aspectChangedSignificantly)) {
      _enqueueWindowResize(() => _autoFitWindowToAspect(effectiveAspect, gen));
    }
  }

  double? _overrideAspectRatio() {
    if (_aspectRatioIndex <= 0 || _aspectRatioIndex >= _aspectRatios.length) {
      return null;
    }
    final raw = _aspectRatios[_aspectRatioIndex];
    final parts = raw.split(':');
    if (parts.length == 2) {
      final num? w = double.tryParse(parts[0]);
      final num? h = double.tryParse(parts[1]);
      if (w != null && h != null && h > 0) {
        return w / h;
      }
    }
    return null;
  }

  void _enqueueWindowResize(Future<void> Function() task) {
    _windowResizeQueue = _windowResizeQueue.then((_) => task()).catchError((Object e) {
      debugPrint('Window resize warning: $e');
    });
  }

  Future<void> _autoFitWindowToAspect(double aspect, int generation) async {
    if (!_isDesktop || !_isPlayerActive || _isFullscreen) return;
    if (generation != _mediaLoadGeneration) return;
    if (aspect <= 0 || !aspect.isFinite) return;

    try {
      if (await windowManager.isMaximized() || await windowManager.isFullScreen()) {
        return;
      }
      if (generation != _mediaLoadGeneration || !_isPlayerActive || _isFullscreen) {
        return;
      }

      final bounds = await windowManager.getBounds();
      final center = bounds.center;

      double workLeft = 0.0;
      double workTop = 0.0;
      double workW = 1440.0;
      double workH = 860.0;

      bool gotDisplayWorkArea = false;
      try {
        final displays = await screenRetriever.getAllDisplays();
        Display? activeDisplay;
        for (final d in displays) {
          final pos = d.visiblePosition ?? Offset.zero;
          final sz = d.visibleSize ?? d.size;
          final rect = Rect.fromLTWH(pos.dx, pos.dy, sz.width, sz.height);
          if (rect.contains(center)) {
            activeDisplay = d;
            break;
          }
        }
        activeDisplay ??= await screenRetriever.getPrimaryDisplay();
        final vPos = activeDisplay.visiblePosition ?? Offset.zero;
        final vSize = activeDisplay.visibleSize ?? activeDisplay.size;
        if (vSize.width > 0 && vSize.height > 0) {
          workLeft = vPos.dx;
          workTop = vPos.dy;
          workW = vSize.width;
          workH = vSize.height;
          gotDisplayWorkArea = true;
        }
      } catch (_) {}

      if (!gotDisplayWorkArea) {
        final views = WidgetsBinding.instance.platformDispatcher.views;
        if (views.isNotEmpty) {
          final display = views.first.display;
          final dpr = display.devicePixelRatio > 0 ? display.devicePixelRatio : 1.0;
          workW = display.size.width / dpr;
          workH = math.max(320.0, (display.size.height / dpr) - 48.0);
        }
      }

      const minW = 260.0;
      const minH = 220.0;

      // Expand to the largest window size within the usable screen work area
      // that matches the video's aspect ratio (e.g., full height for vertical videos).
      final workAspect = workW / workH;
      double targetW;
      double targetH;

      if (aspect < workAspect) {
        targetH = workH;
        targetW = targetH * aspect;
      } else {
        targetW = workW;
        targetH = targetW / aspect;
      }

      if (targetW < minW) {
        targetW = minW;
        targetH = (targetW / aspect).clamp(minH, workH);
      }
      if (targetH < minH) {
        targetH = minH;
        targetW = (targetH * aspect).clamp(minW, workW);
      }

      targetW = targetW.clamp(minW, workW).roundToDouble();
      targetH = targetH.clamp(minH, workH).roundToDouble();

      _awaitingAutoFit = false;
      _lastFittedAspect = aspect;
      _lastFittedGeneration = generation;

      if ((bounds.width - targetW).abs() < 2.0 &&
          (bounds.height - targetH).abs() < 2.0) {
        if (_initialAutoFitCompleter != null && !_initialAutoFitCompleter!.isCompleted) {
          _initialAutoFitCompleter!.complete();
        }
        return;
      }

      final newLeft = (workLeft + (workW - targetW) / 2.0).roundToDouble();
      final newTop = (workTop + (workH - targetH) / 2.0).roundToDouble();

      await windowManager.setBounds(
        Rect.fromLTWH(newLeft, newTop, targetW, targetH),
      );
      _hasAutoResizedForPlayer = true;
      if (_initialAutoFitCompleter != null && !_initialAutoFitCompleter!.isCompleted) {
        _initialAutoFitCompleter!.complete();
      }
    } catch (e) {
      debugPrint('Auto-fit window error: $e');
      if (_initialAutoFitCompleter != null && !_initialAutoFitCompleter!.isCompleted) {
        _initialAutoFitCompleter!.complete();
      }
    }
  }

  Future<void> _capturePrePlayerBoundsIfNeeded() async {
    if (!_isDesktop || _prePlayerBounds != null) return;
    try {
      if (!await windowManager.isMaximized() && !await windowManager.isFullScreen()) {
        _prePlayerBounds = await windowManager.getBounds();
      }
    } catch (_) {}
  }

  Future<void> _restorePrePlayerBounds() async {
    final saved = _prePlayerBounds;
    _prePlayerBounds = null;
    final shouldRestore = _hasAutoResizedForPlayer;
    _hasAutoResizedForPlayer = false;
    if (!_isDesktop || !shouldRestore || saved == null) return;
    try {
      if (await windowManager.isMaximized() || await windowManager.isFullScreen()) {
        return;
      }
      await windowManager.setBounds(saved);
    } catch (e) {
      debugPrint('Restore pre-player bounds warning: $e');
    }
  }

  Future<void> _applyEngineProperties(
    NativePlayer native,
    Map<String, String> props,
  ) async {
    for (final entry in props.entries) {
      try {
        await native.setProperty(entry.key, entry.value);
      } catch (e) {
        debugPrint('Engine property ${entry.key}=${entry.value} skipped: $e');
      }
    }
  }

  Future<void> _configureVideoEngine() async {
    final native = _nativePlayer;
    if (native == null) return;

    try {
      await native.setProperty('profile', 'fast');
    } catch (e) {
      debugPrint('Profile fast warning: $e');
    }

    await _applyEngineProperties(native, {
      'hwdec': _hwdecMode,
      'hwdec-codecs': 'all',
      'vd-lavc-dr': 'auto',
      'vd-lavc-threads': '0',
      'dither': 'no',
      'dither-depth': 'no',
      'hdr-compute-peak': 'no',
      'allow-delayed-peak-detect': 'yes',
      'tone-mapping': 'mobius',
      'scale': 'bilinear',
      'dscale': 'bilinear',
      'cscale': 'bilinear',
      'correct-downscaling': 'no',
      'linear-downscaling': 'no',
      'sigmoid-upscaling': 'no',
      'interpolation': 'no',
      'deband': _debandEnabled ? 'yes' : 'no',
      'opengl-pbo': 'no',
      'framedrop': 'vo',
      'video-sync': 'audio',
      'cache': 'auto',
      'demuxer-thread': 'yes',
      'demuxer-readahead-secs': '10',
      'demuxer-max-bytes': '96MiB',
      'demuxer-max-back-bytes': '32MiB',
      'audio-channels': 'auto-safe',
      'volume-max': '150',
      'keep-open': 'yes',
      'sub-auto': 'fuzzy',
      'audio-pitch-correction': 'yes',
      'osd-level': '0',
      'screenshot-format': 'png',
    });

    // Configure screenshot directory asynchronously without delaying startup
    unawaited(() async {
      try {
        final docs = await getApplicationDocumentsDirectory();
        final shotDir = Directory(
          '${docs.path}${Platform.pathSeparator}FEPlayer_Media${Platform.pathSeparator}Screenshots',
        );
        if (!await shotDir.exists()) {
          await shotDir.create(recursive: true);
        }
        await native.setProperty('screenshot-directory', shotDir.path);
      } catch (_) {}
    }());
  }

  Future<void> _setEngineProperty(String property, String value) async {
    final native = _nativePlayer;
    if (native == null) return;
    try {
      await native.setProperty(property, value);
    } catch (e) {
      debugPrint('Engine setProperty($property=$value) error: $e');
    }
  }

  void showOsd(String message, {IconData icon = Icons.tune_rounded}) {
    _osdMessage = message;
    _osdIcon = icon;
    _showOsdPill = true;
    notifyListeners();

    _osdTimer?.cancel();
    _osdTimer = Timer(const Duration(milliseconds: 1600), () {
      _showOsdPill = false;
      notifyListeners();
    });
  }

  void _handleMediaCompleted() {
    if (_sleepTimerOption == SleepTimerOption.endOfTrack) {
      setSleepTimer(SleepTimerOption.off);
      closePlayer();
      return;
    }

    if (_loopMode == PlayerLoopMode.one) {
      player.seek(Duration.zero);
      player.play();
    } else if (_loopMode == PlayerLoopMode.all) {
      if (_playlist.isNotEmpty) {
        final nextIndex = (_currentPlaylistIndex + 1) % _playlist.length;
        playPlaylistItem(nextIndex);
      } else {
        player.seek(Duration.zero);
        player.play();
      }
    }
  }

  Future<void> _initBrightnessAndVolume() async {
    try {
      if (_isMobile) {
        _mobileBrightness = await ScreenBrightness().application;
        VolumeController.instance.showSystemUI = false;
        VolumeController.instance.addListener((vol) {
          _volume = vol;
          _isMuted = _volume == 0.0;
          notifyListeners();
        });
        _volume = await VolumeController.instance.getVolume();
        notifyListeners();
      }
    } catch (_) {}
  }

  void _syncAudioServiceNotification() {
    audioHandler?.updateMedia(
      title: _fileName,
      artist: "FE Player - Multimedia Organizer",
      duration: _duration,
      position: _position,
      isPlaying: _isPlaying,
      speed: _playbackSpeed,
    );
  }

  void openPlayer() {
    if (!_isPlayerActive) {
      _enqueueWindowResize(_capturePrePlayerBoundsIfNeeded);
    }
    _isPlayerActive = true;
    _controlsVisible = true;
    _startHideControlsTimer();
    notifyListeners();
  }

  void closePlayer() {
    player.pause();
    _awaitingAutoFit = false;
    _mediaLoadGeneration++;
    _isPlayerActive = false;
    if (_isFullscreen) {
      _isFullscreen = false;
      if (_isDesktop) {
        windowManager.setFullScreen(false);
      }
    }
    _restoreOrientationAndBars();
    _enqueueWindowResize(_restorePrePlayerBounds);
    notifyListeners();
  }

  // Loop Mode Toggle (Off -> Loop 1 -> Loop All)
  void toggleLoopMode() {
    switch (_loopMode) {
      case PlayerLoopMode.off:
        _loopMode = PlayerLoopMode.one;
        break;
      case PlayerLoopMode.one:
        _loopMode = PlayerLoopMode.all;
        break;
      case PlayerLoopMode.all:
        _loopMode = PlayerLoopMode.off;
        break;
    }
    notifyListeners();
  }

  // Sleep Timer Configuration
  void setSleepTimer(SleepTimerOption option) {
    _sleepTimerOption = option;
    _sleepCountdownTimer?.cancel();
    _sleepTimerRemaining = null;

    int seconds = 0;
    switch (option) {
      case SleepTimerOption.off:
        notifyListeners();
        return;
      case SleepTimerOption.min15:
        seconds = 15 * 60;
        break;
      case SleepTimerOption.min30:
        seconds = 30 * 60;
        break;
      case SleepTimerOption.min45:
        seconds = 45 * 60;
        break;
      case SleepTimerOption.min60:
        seconds = 60 * 60;
        break;
      case SleepTimerOption.endOfTrack:
        notifyListeners();
        return;
    }

    _sleepTimerRemaining = Duration(seconds: seconds);
    _sleepCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepTimerRemaining != null && _sleepTimerRemaining!.inSeconds > 0) {
        _sleepTimerRemaining = _sleepTimerRemaining! - const Duration(seconds: 1);
        notifyListeners();
      } else {
        timer.cancel();
        _sleepTimerOption = SleepTimerOption.off;
        _sleepTimerRemaining = null;
        closePlayer();
      }
    });

    notifyListeners();
  }

  String get sleepTimerLabel {
    switch (_sleepTimerOption) {
      case SleepTimerOption.off:
        return "Sleep Timer Off";
      case SleepTimerOption.min15:
        return "15 min";
      case SleepTimerOption.min30:
        return "30 min";
      case SleepTimerOption.min45:
        return "45 min";
      case SleepTimerOption.min60:
        return "60 min";
      case SleepTimerOption.endOfTrack:
        return "End of Track";
    }
  }

  // Toggle Background Playback Mode
  void toggleBackgroundPlayback() {
    _isBackgroundPlaybackEnabled = !_isBackgroundPlaybackEnabled;
    notifyListeners();
  }

  // Sidebar toggle
  void toggleSidebar() {
    _sidebarVisible = !_sidebarVisible;
    if (_sidebarVisible) {
      _controlsVisible = true;
      _cancelHideControlsTimer();
    } else if (_isPlaying) {
      _startHideControlsTimer();
    }
    notifyListeners();
  }

  // 3.5 Seconds Inactivity Auto-Hide Logic
  void onUserInteraction() {
    if (!_controlsVisible) {
      _controlsVisible = true;
      notifyListeners();
    }
    if (_isPlaying && !_sidebarVisible && !_isDraggingSeek) {
      _startHideControlsTimer();
    }
  }

  void onMouseExitScreen() {
    if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      if (_isPlaying && !_sidebarVisible && !_isDraggingSeek) {
        _cancelHideControlsTimer();
        _controlsVisible = false;
        notifyListeners();
      }
    }
  }

  void _startHideControlsTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 5), () {
      if (_isPlaying && !_sidebarVisible && !_isDraggingSeek) {
        _controlsVisible = false;
        notifyListeners();
      }
    });
  }

  void _cancelHideControlsTimer() {
    _hideControlsTimer?.cancel();
  }

  void toggleControlsVisibility() {
    _controlsVisible = !_controlsVisible;
    if (_controlsVisible) {
      if (_isPlaying && !_sidebarVisible) {
        _startHideControlsTimer();
      }
    } else {
      _cancelHideControlsTimer();
    }
    notifyListeners();
  }

  // Play / Pause toggle
  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await player.pause();
      _triggerPlayPauseOverlay(false);
    } else {
      if (_fileName == "No File Loaded" && _playlist.isNotEmpty) {
        await playPlaylistItem(0);
      } else {
        await player.play();
        _triggerPlayPauseOverlay(true);
      }
    }
    notifyListeners();
  }

  void _triggerPlayPauseOverlay(bool isPlay) {
    _isOverlayPlayIcon = isPlay;
    _showPlayPauseOverlay = true;
    notifyListeners();

    _overlayTimer?.cancel();
    _overlayTimer = Timer(const Duration(milliseconds: 650), () {
      _showPlayPauseOverlay = false;
      notifyListeners();
    });
  }

  // Seek
  Future<void> seek(Duration targetPosition) async {
    final clamped = targetPosition < Duration.zero
        ? Duration.zero
        : (_duration > Duration.zero && targetPosition > _duration
            ? _duration
            : targetPosition);
    await player.seek(clamped);
  }

  // Relative Seek (configurable seconds)
  Future<void> seekRelative(int seconds, {bool showBadge = true}) async {
    final newPos = _position + Duration(seconds: seconds);
    await seek(newPos);

    if (showBadge) {
      if (seconds < 0) {
        _showSeekLeftFeedback = true;
        _seekLeftTimer?.cancel();
        _seekLeftTimer = Timer(const Duration(milliseconds: 650), () {
          _showSeekLeftFeedback = false;
          notifyListeners();
        });
      } else {
        _showSeekRightFeedback = true;
        _seekRightTimer?.cancel();
        _seekRightTimer = Timer(const Duration(milliseconds: 650), () {
          _showSeekRightFeedback = false;
          notifyListeners();
        });
      }
    } else {
      final sign = seconds >= 0 ? '+' : '';
      showOsd(
        'Seek $sign${seconds}s (${formatDuration(newPos < Duration.zero ? Duration.zero : newPos)})',
        icon: seconds >= 0 ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
      );
    }
    onUserInteraction();
  }

  // Frame Stepping (. and ,)
  Future<void> frameStep({bool forward = true}) async {
    if (_isPlaying) {
      await player.pause();
    }
    // Step by ~1 frame (1/30s = 33ms) via seek for rock-solid compatibility across all media_kit versions
    final stepMs = forward ? 33 : -33;
    final target = _position + Duration(milliseconds: stepMs);
    await seek(target);
    showOsd(
      forward ? 'Frame Step +1' : 'Frame Step -1',
      icon: forward ? Icons.skip_next_rounded : Icons.skip_previous_rounded,
    );
  }

  // Horizontal Drag to Seek
  void startHorizontalSeek(Duration currentPos) {
    _isDraggingSeek = true;
    _dragSeekTarget = currentPos;
    _cancelHideControlsTimer();
    _controlsVisible = true;
    notifyListeners();
  }

  void updateHorizontalSeek(double deltaSeconds) {
    final newSecs = (_dragSeekTarget.inSeconds + deltaSeconds)
        .clamp(0, _duration.inSeconds.toDouble());
    _dragSeekTarget = Duration(seconds: newSecs.toInt());
    notifyListeners();
  }

  Future<void> endHorizontalSeek() async {
    if (_isDraggingSeek) {
      await seek(_dragSeekTarget);
      _isDraggingSeek = false;
      onUserInteraction();
      notifyListeners();
    }
  }

  // Dynamic Audio Volume Control (0% - 150%)
  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, _isMobile ? 1.0 : maxVolume);
    _isMuted = _volume == 0.0;
    if (_volume > 0.0) {
      _volumeBeforeMute = _volume;
    }

    if (_isMobile) {
      try {
        VolumeController.instance.setVolume(_volume.clamp(0.0, 1.0));
      } catch (_) {}
    }
    await player.setVolume(_volume * 100.0);

    // Trigger Vertical Volume HUD
    _showVolumeHud = true;
    notifyListeners();
    _volumeHudTimer?.cancel();
    _volumeHudTimer = Timer(const Duration(milliseconds: 1800), () {
      _showVolumeHud = false;
      notifyListeners();
    });
    onUserInteraction();
  }

  Future<void> adjustVolume(double delta) async {
    await setVolume(_volume + delta);
  }

  Future<void> toggleMute() async {
    if (_isMuted) {
      _isMuted = false;
      await setVolume(_volumeBeforeMute > 0 ? _volumeBeforeMute : 0.5);
    } else {
      if (_volume > 0) _volumeBeforeMute = _volume;
      _isMuted = true;
      await setVolume(0);
    }
  }

  // Dynamic Brightness Control
  // Desktop: Real hardware video brightness (-100 to +100)
  // Mobile: System/Application screen brightness (0.05 to 1.0)
  Future<void> setBrightness(double normalizedValue) async {
    if (_isDesktop) {
      final val = ((normalizedValue.clamp(0.0, 1.0) * 200.0) - 100.0).round();
      await setVideoBrightness(val);
      return;
    }

    _mobileBrightness = normalizedValue.clamp(0.05, 1.0);
    try {
      if (_isMobile) {
        await ScreenBrightness().setApplicationScreenBrightness(_mobileBrightness);
      }
    } catch (_) {}

    _triggerBrightnessHud();
  }

  Future<void> setVideoBrightness(int value) async {
    _videoBrightness = value.clamp(-100, 100);
    await _setEngineProperty('brightness', _videoBrightness.toString());
    _triggerBrightnessHud();
    showOsd(
      'Brightness: ${_videoBrightness > 0 ? "+$_videoBrightness" : "$_videoBrightness"}',
      icon: Icons.brightness_6_rounded,
    );
  }

  Future<void> adjustBrightness(double deltaNormalized) async {
    if (_isDesktop) {
      // deltaNormalized of 0.025 => +5 brightness step
      final step = (deltaNormalized * 200.0).round();
      await setVideoBrightness(_videoBrightness + (step == 0 ? (deltaNormalized > 0 ? 1 : -1) : step));
    } else {
      await setBrightness(_mobileBrightness + deltaNormalized);
    }
  }

  Future<void> adjustVideoBrightnessStep(int step) async {
    if (_isDesktop) {
      await setVideoBrightness(_videoBrightness + step);
    } else {
      await setBrightness(_mobileBrightness + (step / 100.0));
    }
  }

  void _triggerBrightnessHud() {
    _showBrightnessHud = true;
    notifyListeners();
    _brightnessHudTimer?.cancel();
    _brightnessHudTimer = Timer(const Duration(milliseconds: 1800), () {
      _showBrightnessHud = false;
      notifyListeners();
    });
    onUserInteraction();
  }

  // Video Equalizer (Contrast, Gamma, Saturation)
  Future<void> setContrast(int value) async {
    _contrast = value.clamp(-100, 100);
    await _setEngineProperty('contrast', _contrast.toString());
    showOsd('Contrast: ${_contrast > 0 ? "+$_contrast" : "$_contrast"}', icon: Icons.contrast_rounded);
  }

  Future<void> adjustContrast(int delta) async {
    await setContrast(_contrast + delta);
  }

  Future<void> setGamma(int value) async {
    _gamma = value.clamp(-100, 100);
    await _setEngineProperty('gamma', _gamma.toString());
    showOsd('Gamma: ${_gamma > 0 ? "+$_gamma" : "$_gamma"}', icon: Icons.tonality_rounded);
  }

  Future<void> adjustGamma(int delta) async {
    await setGamma(_gamma + delta);
  }

  Future<void> setSaturation(int value) async {
    _saturation = value.clamp(-100, 100);
    await _setEngineProperty('saturation', _saturation.toString());
    showOsd('Saturation: ${_saturation > 0 ? "+$_saturation" : "$_saturation"}', icon: Icons.color_lens_rounded);
  }

  Future<void> adjustSaturation(int delta) async {
    await setSaturation(_saturation + delta);
  }

  Future<void> resetVideoEqualizer() async {
    _videoBrightness = 0;
    _contrast = 0;
    _gamma = 0;
    _saturation = 0;
    await _setEngineProperty('brightness', '0');
    await _setEngineProperty('contrast', '0');
    await _setEngineProperty('gamma', '0');
    await _setEngineProperty('saturation', '0');
    showOsd('Video Equalizer Reset', icon: Icons.restart_alt_rounded);
  }

  // Video Geometry: Zoom, Pan, Rotate, Aspect Ratio
  Future<void> setZoom(double value) async {
    _videoZoom = value.clamp(-2.0, 3.0);
    await _setEngineProperty('video-zoom', _videoZoom.toStringAsFixed(2));
    _syncOptimalVideoSurfaceSize();
    showOsd('Zoom: ${(_videoZoom * 100).round()}%', icon: Icons.zoom_in_rounded);
  }

  Future<void> adjustZoom(double delta) async {
    await setZoom(_videoZoom + delta);
  }

  Future<void> adjustPan(double dx, double dy) async {
    _videoPanX = (_videoPanX + dx).clamp(-1.0, 1.0);
    _videoPanY = (_videoPanY + dy).clamp(-1.0, 1.0);
    await _setEngineProperty('video-pan-x', _videoPanX.toStringAsFixed(2));
    await _setEngineProperty('video-pan-y', _videoPanY.toStringAsFixed(2));
    showOsd('Pan: (${_videoPanX.toStringAsFixed(1)}, ${_videoPanY.toStringAsFixed(1)})', icon: Icons.open_with_rounded);
  }

  Future<void> rotateVideo90() async {
    _videoRotate = (_videoRotate + 90) % 360;
    await _setEngineProperty('video-rotate', _videoRotate.toString());
    if (_isDesktop && _isPlayerActive && !_isFullscreen) {
      _awaitingAutoFit = true;
      _lastFittedAspect = null;
      _mediaOpenedAt = DateTime.now();
    }
    showOsd('Rotate: $_videoRotate°', icon: Icons.rotate_right_rounded);
  }

  Future<void> resetVideoGeometry() async {
    _videoZoom = 0.0;
    _videoPanX = 0.0;
    _videoPanY = 0.0;
    _videoRotate = 0;
    _aspectRatioIndex = 0;
    await _setEngineProperty('video-zoom', '0');
    await _setEngineProperty('video-pan-x', '0');
    await _setEngineProperty('video-pan-y', '0');
    await _setEngineProperty('video-rotate', '0');
    await _setEngineProperty('video-aspect-override', 'no');
    _syncOptimalVideoSurfaceSize();
    if (_isDesktop && _isPlayerActive && !_isFullscreen) {
      _awaitingAutoFit = true;
      _lastFittedAspect = null;
      _mediaOpenedAt = DateTime.now();
    }
    showOsd('Video Geometry Reset', icon: Icons.fit_screen_rounded);
  }

  Future<void> cycleAspectRatio() async {
    _aspectRatioIndex = (_aspectRatioIndex + 1) % _aspectRatios.length;
    await _setEngineProperty('video-aspect-override', _aspectRatios[_aspectRatioIndex]);
    if (_isDesktop && _isPlayerActive && !_isFullscreen) {
      final override = _overrideAspectRatio();
      if (override != null) {
        final gen = _mediaLoadGeneration;
        _awaitingAutoFit = true;
        _enqueueWindowResize(() => _autoFitWindowToAspect(override, gen));
      } else {
        final rect = videoController.rect.value;
        if (rect != null && rect.width > 0 && rect.height > 0) {
          _awaitingAutoFit = true;
          _onVideoDimensionsAvailable(rect.width, rect.height);
        }
      }
    }
    showOsd('Aspect Ratio: $aspectRatioLabel', icon: Icons.aspect_ratio_rounded);
  }

  // Filters & Hardware Decoding (cycles AUTO -> COPY -> OFF)
  Future<void> toggleHwdec() async {
    _userPinnedHwdec = true;
    if (_hwdecMode == 'auto-safe') {
      _hwdecMode = 'auto-copy';
    } else if (_hwdecMode == 'auto-copy') {
      _hwdecMode = 'no';
    } else {
      _hwdecMode = 'auto-safe';
    }
    await _setEngineProperty('hwdec', _hwdecMode);
    showOsd('Hardware Decoding: $hwdecLabel', icon: Icons.memory_rounded);
  }

  Future<void> toggleDeinterlace() async {
    _deinterlaceEnabled = !_deinterlaceEnabled;
    await _setEngineProperty('deinterlace', _deinterlaceEnabled ? 'yes' : 'no');
    showOsd('Deinterlace: ${_deinterlaceEnabled ? "ON" : "OFF"}', icon: Icons.deblur_rounded);
  }

  Future<void> toggleDeband() async {
    _debandEnabled = !_debandEnabled;
    await _setEngineProperty('deband', _debandEnabled ? 'yes' : 'no');
    showOsd('Deband: ${_debandEnabled ? "ON" : "OFF"}', icon: Icons.gradient_rounded);
  }

  Future<void> toggleAlwaysOnTop() async {
    if (!_isDesktop) return;
    _alwaysOnTop = !_alwaysOnTop;
    await windowManager.setAlwaysOnTop(_alwaysOnTop);
    showOsd('Always On Top: ${_alwaysOnTop ? "ON" : "OFF"}', icon: Icons.push_pin_rounded);
  }

  // Looping (A-B Loop & File Loop)
  void toggleABLoop() {
    if (_abLoopA == null) {
      _abLoopA = _position;
      _abLoopB = null;
      showOsd('A-B Loop: A set (${formatDuration(_abLoopA!)})', icon: Icons.repeat_rounded);
    } else if (_abLoopB == null) {
      if (_position > _abLoopA!) {
        _abLoopB = _position;
        showOsd(
          'A-B Loop: ${formatDuration(_abLoopA!)} → ${formatDuration(_abLoopB!)}',
          icon: Icons.repeat_on_rounded,
        );
      } else {
        _abLoopA = null;
        _abLoopB = null;
        showOsd('A-B Loop Cleared', icon: Icons.repeat_rounded);
      }
    } else {
      _abLoopA = null;
      _abLoopB = null;
      showOsd('A-B Loop Cleared', icon: Icons.repeat_rounded);
    }
  }

  Future<void> toggleLoopFile() async {
    _loopFile = !_loopFile;
    await player.setPlaylistMode(_loopFile ? PlaylistMode.single : PlaylistMode.none);
    showOsd('Loop File: ${_loopFile ? "ON" : "OFF"}', icon: Icons.loop_rounded);
  }

  // Subtitle & Audio Track Cycling + Sync Delays
  Future<void> toggleSubVisibility() async {
    _subVisible = !_subVisible;
    await _setEngineProperty('sub-visibility', _subVisible ? 'yes' : 'no');
    showOsd('Subtitles: ${_subVisible ? "Visible" : "Hidden"}', icon: Icons.subtitles_rounded);
  }

  Future<void> adjustSubDelay(double delta) async {
    _subDelay = double.parse((_subDelay + delta).toStringAsFixed(1));
    await _setEngineProperty('sub-delay', _subDelay.toString());
    showOsd('Subtitle Delay: ${_subDelay >= 0 ? "+" : ""}${_subDelay.toStringAsFixed(1)}s', icon: Icons.closed_caption_rounded);
  }

  Future<void> adjustSubScale(double delta) async {
    _subScale = double.parse((_subScale + delta).clamp(0.3, 3.0).toStringAsFixed(1));
    await _setEngineProperty('sub-scale', _subScale.toString());
    showOsd('Subtitle Scale: ${_subScale.toStringAsFixed(1)}x', icon: Icons.format_size_rounded);
  }

  Future<void> adjustAudioDelay(double delta) async {
    _audioDelay = double.parse((_audioDelay + delta).toStringAsFixed(1));
    await _setEngineProperty('audio-delay', _audioDelay.toString());
    showOsd('Audio Delay: ${_audioDelay >= 0 ? "+" : ""}${_audioDelay.toStringAsFixed(1)}s', icon: Icons.audiotrack_rounded);
  }

  Future<void> cycleSubtitleTrack({bool reverse = false}) async {
    final subs = _tracks.subtitle.where((t) => t.id != 'auto').toList();
    if (subs.isEmpty) {
      showOsd('No Subtitle Tracks', icon: Icons.subtitles_off_rounded);
      return;
    }
    final currentIdx = subs.indexWhere((t) => t.id == _selectedSubtitleTrack.id);
    final nextIdx = reverse
        ? (currentIdx <= 0 ? subs.length - 1 : currentIdx - 1)
        : (currentIdx + 1) % subs.length;
    final next = subs[nextIdx];
    await setSubtitleTrack(next);
    final label = next.id == 'no'
        ? 'Off'
        : (next.title ?? next.language ?? 'Track ${next.id}');
    showOsd('Subtitle: $label', icon: Icons.subtitles_rounded);
  }

  Future<void> cycleAudioTrack() async {
    final audios = _tracks.audio.where((t) => t.id != 'auto' && t.id != 'no').toList();
    if (audios.isEmpty) {
      showOsd('No Audio Tracks', icon: Icons.audiotrack_rounded);
      return;
    }
    final currentIdx = audios.indexWhere((t) => t.id == _selectedAudioTrack.id);
    final next = audios[(currentIdx + 1) % audios.length];
    await setAudioTrack(next);
    final label = next.title ?? next.language ?? 'Track ${next.id}';
    showOsd('Audio: $label', icon: Icons.audiotrack_rounded);
  }

  // Screenshot via hardware video engine
  Future<void> takeScreenshot({bool includeSubtitles = true}) async {
    try {
      final bytes = await player.screenshot(includeLibassSubtitles: includeSubtitles);
      if (bytes == null) {
        showOsd('Screenshot unavailable', icon: Icons.camera_alt_rounded);
        return;
      }
      final docs = await getApplicationDocumentsDirectory();
      final shotDir = Directory(
        '${docs.path}${Platform.pathSeparator}FEPlayer_Media${Platform.pathSeparator}Screenshots',
      );
      if (!await shotDir.exists()) {
        await shotDir.create(recursive: true);
      }
      final ts = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
      final file = File('${shotDir.path}${Platform.pathSeparator}FEPlayer_$ts.png');
      await file.writeAsBytes(bytes);
      showOsd('Screenshot saved', icon: Icons.camera_alt_rounded);
    } catch (e) {
      debugPrint('Screenshot error: $e');
      showOsd('Screenshot failed', icon: Icons.error_outline_rounded);
    }
  }

  // Screen Rotation Toggle (Portrait <-> Landscape)
  Future<void> toggleOrientation() async {
    _isLandscape = !_isLandscape;
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      if (_isLandscape) {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
    }
    notifyListeners();
  }

  // Fullscreen & Orientation Switching
  Future<void> toggleFullscreen() async {
    _isFullscreen = !_isFullscreen;

    if (_isDesktop) {
      await windowManager.setFullScreen(_isFullscreen);
    } else {
      // Mobile Responsive Orientation & Immersive System Mode
      if (_isFullscreen) {
        _isLandscape = true;
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        _isLandscape = false;
        await _restoreOrientationAndBars();
      }
    }
    notifyListeners();
  }

  Future<void> _restoreOrientationAndBars() async {
    if (_isMobile) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  // Playback Rate / Speed
  Future<void> setPlaybackRate(double speed) async {
    _playbackSpeed = double.parse(speed.clamp(0.25, 4.0).toStringAsFixed(2));
    await player.setRate(_playbackSpeed);
    showOsd('Speed: ${_playbackSpeed}x', icon: Icons.speed_rounded);
    notifyListeners();
  }

  // Click/Press & Hold on screen -> temporary 2.0x speed
  Future<void> startHoldSpeedBoost() async {
    if (_isHoldSpeedBoost || !_isPlaying) return;
    _speedBeforeHold = _playbackSpeed;
    _isHoldSpeedBoost = true;
    notifyListeners();
    await player.setRate(2.0);
  }

  Future<void> endHoldSpeedBoost() async {
    if (!_isHoldSpeedBoost) return;
    _isHoldSpeedBoost = false;
    final restoreSpeed = _speedBeforeHold;
    notifyListeners();
    await player.setRate(restoreSpeed);
  }

  // Audio Track / Dual Language Switching
  Future<void> setAudioTrack(AudioTrack track) async {
    _selectedAudioTrack = track;
    await player.setAudioTrack(track);
    notifyListeners();
  }

  // Subtitle Track Switching
  Future<void> setSubtitleTrack(SubtitleTrack track) async {
    _selectedSubtitleTrack = track;
    await player.setSubtitleTrack(track);
    notifyListeners();
  }

  // Load external subtitle (.srt / .vtt / .ass / .ssa)
  Future<void> loadExternalSubtitle() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['srt', 'vtt', 'ass', 'ssa'],
    );
    if (result != null && result.files.isNotEmpty) {
      final file = result.files.single;
      if (!kIsWeb && file.path != null) {
        await player.setSubtitleTrack(SubtitleTrack.uri(file.path!, title: file.name));
        showOsd('Loaded Subtitle: ${file.name}', icon: Icons.subtitles_rounded);
        notifyListeners();
      }
    }
  }

  // Playlist management
  Future<void> playPlaylistItem(int index) async {
    if (index >= 0 && index < _playlist.length) {
      _currentPlaylistIndex = index;
      final item = _playlist[index];
      await loadMedia(item.pathOrUrl, name: item.title);
    }
  }

  Future<void> playNext() async {
    if (_playlist.isEmpty) return;
    final next = _currentPlaylistIndex + 1;
    if (next < _playlist.length) {
      await playPlaylistItem(next);
      showOsd('Next: ${_playlist[next].title}', icon: Icons.skip_next_rounded);
    }
  }

  Future<void> playPrevious() async {
    if (_playlist.isEmpty) return;
    final prev = _currentPlaylistIndex - 1;
    if (prev >= 0) {
      await playPlaylistItem(prev);
      showOsd('Previous: ${_playlist[prev].title}', icon: Icons.skip_previous_rounded);
    }
  }

  void addToPlaylist(String pathOrUrl, String title, {bool isNetwork = false}) {
    _playlist.add(PlaylistItem(title: title, pathOrUrl: pathOrUrl, isNetwork: isNetwork));
    notifyListeners();
  }

  void removeFromPlaylist(int index) {
    if (index >= 0 && index < _playlist.length) {
      _playlist.removeAt(index);
      if (_currentPlaylistIndex == index) {
        _currentPlaylistIndex = -1;
      }
      notifyListeners();
    }
  }

  // Open Local File
  Future<void> openFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        withData: kIsWeb,
        allowedExtensions: MediaFormats.allExtensions,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.single;
        _fileName = file.name;
        notifyListeners();

        if (kIsWeb) {
          if (file.bytes != null) {
            final dataUri = Uri.dataFromBytes(file.bytes!, mimeType: 'video/mp4').toString();
            addToPlaylist(dataUri, file.name, isNetwork: false);
            _currentPlaylistIndex = _playlist.length - 1;
            await loadMedia(dataUri, name: file.name);
          }
        } else {
          if (file.path != null) {
            addToPlaylist(file.path!, file.name, isNetwork: false);
            _currentPlaylistIndex = _playlist.length - 1;
            await loadMedia(file.path!, name: file.name);
          }
        }
      }
    } catch (e) {
      debugPrint("File picker error: $e");
    }
  }

  // Load URL or File Path
  Future<void> loadMedia(String pathOrUrl, {String? name}) async {
    if (_isDesktop && !_isPlayerActive) {
      _enqueueWindowResize(_capturePrePlayerBoundsIfNeeded);
    }
    _fileName = name ?? pathOrUrl.split('/').last.split('\\').last;
    _isAudioOnly = MediaFormats.isAudioPath(pathOrUrl) || MediaFormats.isAudioPath(_fileName);
    if (!_userPinnedHwdec && !kIsWeb && Platform.isWindows) {
      // QuickTime .mov (ProRes, 10-bit 4:2:2, HDR) avoids D3D11/ANGLE zero-copy stalls via copy-back
      final preferredHwdec = (MediaFormats.isMovPath(pathOrUrl) || MediaFormats.isMovPath(_fileName))
          ? 'auto-copy'
          : 'auto-safe';
      if (_hwdecMode != preferredHwdec) {
        _hwdecMode = preferredHwdec;
        unawaited(_setEngineProperty('hwdec', _hwdecMode));
      }
    }
    _abLoopA = null;
    _abLoopB = null;
    _mediaLoadGeneration++;
    _awaitingAutoFit = !_isAudioOnly;
    _lastFittedAspect = null;
    _nativeVideoWidth = null;
    _nativeVideoHeight = null;
    _lastAppliedSurfaceSize = null;
    _mediaOpenedAt = DateTime.now();
    _isPlayerActive = true;
    _controlsVisible = true;
    _startHideControlsTimer();
    if (_isAudioOnly && _initialAutoFitCompleter != null && !_initialAutoFitCompleter!.isCompleted) {
      _initialAutoFitCompleter!.complete();
    }
    notifyListeners();
    await player.open(Media(pathOrUrl));
    await player.play();
    final rect = videoController.rect.value;
    if (rect != null && rect.width > 0 && rect.height > 0) {
      _onVideoDimensionsAvailable(rect.width, rect.height);
    }
    _syncAudioServiceNotification();
    notifyListeners();
  }

  // Handle Keyboard Shortcuts
  void handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return;

    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final alt = HardwareKeyboard.instance.isAltPressed;
    final isRepeat = event is KeyRepeatEvent;

    // --- Arrows with Modifiers ---
    if (key == LogicalKeyboardKey.arrowUp) {
      if (ctrl) {
        adjustVideoBrightnessStep(5);
      } else if (alt) {
        adjustPan(0, 0.05);
      } else {
        adjustVolume(0.05);
      }
      return;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      if (ctrl) {
        adjustVideoBrightnessStep(-5);
      } else if (alt) {
        adjustPan(0, -0.05);
      } else {
        adjustVolume(-0.05);
      }
      return;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (alt) {
        adjustPan(0.05, 0);
      } else if (shift) {
        seekRelative(-1, showBadge: false);
      } else if (ctrl) {
        seekRelative(-30, showBadge: false);
      } else {
        seekRelative(-5);
      }
      return;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      if (alt) {
        adjustPan(-0.05, 0);
      } else if (shift) {
        seekRelative(1, showBadge: false);
      } else if (ctrl) {
        seekRelative(30, showBadge: false);
      } else {
        seekRelative(5);
      }
      return;
    }

    // --- Video Equalizer (1-8 keys) ---
    if (key == LogicalKeyboardKey.digit1 && !ctrl && !alt) {
      adjustContrast(-2);
      return;
    }
    if (key == LogicalKeyboardKey.digit2 && !ctrl && !alt) {
      adjustContrast(2);
      return;
    }
    if (key == LogicalKeyboardKey.digit3 && !ctrl && !alt && !shift) {
      adjustVideoBrightnessStep(-2);
      return;
    }
    if (key == LogicalKeyboardKey.digit4 && !ctrl && !alt) {
      adjustVideoBrightnessStep(2);
      return;
    }
    if (key == LogicalKeyboardKey.digit5 && !ctrl && !alt) {
      adjustGamma(-2);
      return;
    }
    if (key == LogicalKeyboardKey.digit6 && !ctrl && !alt) {
      adjustGamma(2);
      return;
    }
    if (key == LogicalKeyboardKey.digit7 && !ctrl && !alt) {
      adjustSaturation(-2);
      return;
    }
    if (key == LogicalKeyboardKey.digit8 && !ctrl && !alt) {
      adjustSaturation(2);
      return;
    }
    if (key == LogicalKeyboardKey.digit9 && !ctrl && !alt) {
      adjustVolume(-0.02);
      return;
    }
    if (key == LogicalKeyboardKey.digit0) {
      if (ctrl) {
        resetVideoEqualizer();
      } else if (!alt) {
        adjustVolume(0.02);
      }
      return;
    }

    // --- Zoom & Audio Delay (+ / -) ---
    if (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add || key == LogicalKeyboardKey.numpadAdd) {
      if (alt) {
        adjustZoom(0.1);
      } else if (ctrl) {
        adjustAudioDelay(0.1);
      }
      return;
    }
    if (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract) {
      if (alt) {
        adjustZoom(-0.1);
      } else if (ctrl) {
        adjustAudioDelay(-0.1);
      }
      return;
    }

    // --- Playback Speed ([ ] { } Backspace) ---
    if (key == LogicalKeyboardKey.bracketLeft) {
      setPlaybackRate(shift ? _playbackSpeed * 0.5 : _playbackSpeed / 1.1);
      return;
    }
    if (key == LogicalKeyboardKey.bracketRight) {
      setPlaybackRate(shift ? _playbackSpeed * 2.0 : _playbackSpeed * 1.1);
      return;
    }
    if (key == LogicalKeyboardKey.backspace) {
      if (alt) {
        resetVideoGeometry();
      } else {
        setPlaybackRate(1.0);
      }
      return;
    }

    // --- Frame Stepping & Playlist Next/Prev (. , > <) ---
    if (key == LogicalKeyboardKey.period) {
      if (shift) {
        if (!isRepeat) playNext();
      } else {
        frameStep(forward: true);
      }
      return;
    }
    if (key == LogicalKeyboardKey.comma) {
      if (shift) {
        if (!isRepeat) playPrevious();
      } else {
        frameStep(forward: false);
      }
      return;
    }

    // --- Subtitle Delay & Scale (z, x, Shift+G, Shift+F) ---
    if (key == LogicalKeyboardKey.keyZ && !ctrl && !alt) {
      adjustSubDelay(-0.1);
      return;
    }
    if (key == LogicalKeyboardKey.keyX && !ctrl && !alt) {
      adjustSubDelay(0.1);
      return;
    }
    if (key == LogicalKeyboardKey.keyG && shift && !ctrl && !alt) {
      adjustSubScale(0.1);
      return;
    }
    if (key == LogicalKeyboardKey.keyF && shift && !ctrl && !alt) {
      adjustSubScale(-0.1);
      return;
    }

    // Non-repeating toggle/action shortcuts below
    if (isRepeat) return;

    if (key == LogicalKeyboardKey.space || (key == LogicalKeyboardKey.keyP && !ctrl && !alt)) {
      togglePlayPause();
    } else if ((key == LogicalKeyboardKey.keyF && !shift && !ctrl && !alt) ||
        key == LogicalKeyboardKey.f11) {
      toggleFullscreen();
    } else if (key == LogicalKeyboardKey.keyM && !ctrl && !alt) {
      toggleMute();
    } else if (key == LogicalKeyboardKey.home) {
      seek(Duration.zero);
      showOsd('Seek to Start (00:00)', icon: Icons.first_page_rounded);
    } else if (key == LogicalKeyboardKey.keyA && shift && !ctrl && !alt) {
      cycleAspectRatio();
    } else if (key == LogicalKeyboardKey.digit3 && shift && !ctrl && !alt) {
      // '#' key cycles audio track
      cycleAudioTrack();
    } else if (key == LogicalKeyboardKey.keyJ && !ctrl && !alt) {
      cycleSubtitleTrack(reverse: shift);
    } else if (key == LogicalKeyboardKey.keyV && !ctrl && !alt) {
      toggleSubVisibility();
    } else if (key == LogicalKeyboardKey.keyS && !ctrl && !alt) {
      takeScreenshot(includeSubtitles: !shift);
    } else if (key == LogicalKeyboardKey.keyR && ctrl) {
      rotateVideo90();
    } else if (key == LogicalKeyboardKey.keyH && ctrl) {
      toggleHwdec();
    } else if (key == LogicalKeyboardKey.keyD && !ctrl && !alt) {
      toggleDeinterlace();
    } else if (key == LogicalKeyboardKey.keyB && !ctrl && !alt) {
      toggleDeband();
    } else if (key == LogicalKeyboardKey.keyT && shift && !ctrl && !alt) {
      toggleAlwaysOnTop();
    } else if (key == LogicalKeyboardKey.keyL) {
      if (ctrl) {
        toggleSidebar();
      } else if (shift) {
        toggleLoopFile();
      } else {
        toggleABLoop();
      }
    } else if (key == LogicalKeyboardKey.keyQ && !ctrl && !alt) {
      closePlayer();
    } else if (key == LogicalKeyboardKey.escape) {
      if (_isFullscreen) {
        toggleFullscreen();
      } else if (_isPlayerActive) {
        closePlayer();
      }
    }
  }

  String formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    if (hours > 0) {
      return "${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}";
    }
    return "${twoDigits(minutes)}:${twoDigits(seconds)}";
  }

  @override
  void dispose() {
    if (_videoRectListener != null) {
      videoController.rect.removeListener(_videoRectListener!);
    }
    _videoParamsSub?.cancel();
    _hideControlsTimer?.cancel();
    _overlayTimer?.cancel();
    _volumeHudTimer?.cancel();
    _brightnessHudTimer?.cancel();
    _seekLeftTimer?.cancel();
    _seekRightTimer?.cancel();
    _sleepCountdownTimer?.cancel();
    _osdTimer?.cancel();
    player.dispose();
    super.dispose();
  }
}
