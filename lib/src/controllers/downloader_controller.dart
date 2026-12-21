import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/download_item.dart';

class DownloaderController extends ChangeNotifier {
  final YoutubeExplode _yt = YoutubeExplode();
  static const MethodChannel _mediaScannerChannel = MethodChannel('com.example.fe_player/media_scanner');

  final Map<String, Process> _activeProcesses = {};

  bool _isFetching = false;
  bool get isFetching => _isFetching;

  String? _fetchError;
  String? get fetchError => _fetchError;

  String _lastFetchedUrl = "";

  DownloadMetadata? _currentMetadata;
  DownloadMetadata? get currentMetadata => _currentMetadata;

  DownloadFormat _selectedFormat = DownloadFormat.videoMp4;
  DownloadFormat get selectedFormat => _selectedFormat;

  DownloadResolution? _selectedResolution;
  DownloadResolution? get selectedResolution => _selectedResolution;

  final List<ActiveDownload> _activeDownloads = [];
  List<ActiveDownload> get activeDownloads => _activeDownloads;

  final List<ActiveDownload> _completedDownloads = [];
  List<ActiveDownload> get completedDownloads => _completedDownloads;

  // Dynamic Island notification state
  String? _toastMessage;
  String? get toastMessage => _toastMessage;
  bool _showToast = false;
  bool get showToast => _showToast;
  Timer? _toastTimer;

  // Custom callback to notify LibraryController when download finishes
  Function(String path, String title)? onDownloadComplete;

  String? _resolveStreamEnginePath() {
    if (kIsWeb || !Platform.isWindows) return null;
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final candidates = [
      '$exeDir${Platform.pathSeparator}engine${Platform.pathSeparator}fe_stream_engine.exe',
      '${Directory.current.path}${Platform.pathSeparator}windows${Platform.pathSeparator}engine${Platform.pathSeparator}fe_stream_engine.exe',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  String? _resolveJsRuntimePath(String engineExe) {
    final engineDir = File(engineExe).parent.path;
    final runtimePath = '$engineDir${Platform.pathSeparator}fe_js_runtime.exe';
    if (File(runtimePath).existsSync()) return runtimePath;
    return null;
  }

  Map<String, String> get _engineEnvironment => const {
        'PYTHONUTF8': '1',
        'PYTHONIOENCODING': 'utf-8',
        'PYTHONUNBUFFERED': '1',
      };

  // Detected link platform
  String detectPlatform(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('youtube.com') || lower.contains('youtu.be')) {
      return 'YouTube';
    } else if (lower.contains('facebook.com') || lower.contains('fb.watch')) {
      return 'Facebook';
    } else if (lower.contains('instagram.com')) {
      return 'Instagram';
    } else if (lower.contains('tiktok.com')) {
      return 'TikTok';
    } else if (lower.contains('twitter.com') || lower.contains('x.com')) {
      return 'X / Twitter';
    } else if (lower.contains('vimeo.com')) {
      return 'Vimeo';
    } else if (lower.contains('dailymotion.com')) {
      return 'Dailymotion';
    } else if (lower.endsWith('.mp4') || lower.endsWith('.mkv') || lower.endsWith('.webm')) {
      return 'Direct Video Stream';
    }
    return 'Web Stream';
  }

  void setFormat(DownloadFormat format) {
    _selectedFormat = format;
    if (_currentMetadata != null) {
      if (format == DownloadFormat.audioMp3) {
        _selectedResolution = DownloadResolution(
          label: "MP3 Audio",
          height: 0,
          qualityLabel: "320 kbps (High Quality Audio)",
          approxSizeBytes: 8 * 1024 * 1024,
        );
      } else {
        _selectedResolution = _currentMetadata!.availableResolutions.firstWhere(
          (r) => r.label.contains("1080p") || r.label.contains("720p"),
          orElse: () => _currentMetadata!.availableResolutions.first,
        );
      }
    }
    notifyListeners();
  }

  void setResolution(DownloadResolution res) {
    _selectedResolution = res;
    notifyListeners();
  }

  // 1. Fetch Metadata from URL (FE Stream Engine on Windows, Dart fallback elsewhere)
  Future<void> fetchMetadata(String rawUrl) async {
    final url = rawUrl.trim();
    if (url.isEmpty || (url == _lastFetchedUrl && _currentMetadata != null)) return;

    _isFetching = true;
    _fetchError = null;
    _currentMetadata = null;
    _lastFetchedUrl = url;
    notifyListeners();

    try {
      final engineExe = _resolveStreamEnginePath();
      if (engineExe != null) {
        _currentMetadata = await _fetchMetadataWithEngine(engineExe, url);
      } else {
        _currentMetadata = await _fetchMetadataFallback(url);
      }
      setFormat(_selectedFormat);
    } catch (e) {
      _fetchError = _sanitizeErrorMessage(e.toString());
      debugPrint("Metadata fetch error: $e");
    } finally {
      _isFetching = false;
      notifyListeners();
    }
  }

  String _sanitizeErrorMessage(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('private') ||
        lower.contains('sign in') ||
        lower.contains('login') ||
        lower.contains('age-restricted')) {
      return "This media is private, age-restricted, or requires sign-in.";
    }
    if (lower.contains('unavailable') ||
        lower.contains('not available') ||
        lower.contains('404')) {
      return "Media stream is unavailable or removed.";
    }
    if (lower.contains('403') || lower.contains('forbidden')) {
      return "Server blocked or expired stream access (403). Please retry.";
    }
    if (lower.contains('timed out') ||
        lower.contains('timeout') ||
        lower.contains('connection') ||
        lower.contains('network') ||
        lower.contains('getaddrinfo')) {
      return "Network timeout while downloading. Please check connection and retry.";
    }
    if (lower.contains('no space') || lower.contains('permission denied')) {
      return "Insufficient disk space or folder permission denied.";
    }
    if (lower.contains('unsupported url') || lower.contains('unable to extract')) {
      return "Unsupported or invalid media link. Please check the URL.";
    }
    return "Download could not complete. Please retry or try another quality.";
  }

  Future<DownloadMetadata> _fetchMetadataWithEngine(String engineExe, String url) async {
    final engineDir = File(engineExe).parent.path;
    final jsRuntime = _resolveJsRuntimePath(engineExe);
    final args = <String>[
      '--dump-single-json',
      '--no-playlist',
      '--no-warnings',
      '--no-check-certificates',
      '--encoding',
      'utf-8',
      '--ffmpeg-location',
      engineDir,
      if (jsRuntime != null) ...['--js-runtimes', 'quickjs:$jsRuntime'],
      url,
    ];
    final result = await Process.run(
      engineExe,
      args,
      runInShell: false,
      environment: _engineEnvironment,
      stdoutEncoding: const Utf8Codec(allowMalformed: true),
      stderrEncoding: const Utf8Codec(allowMalformed: true),
    ).timeout(const Duration(seconds: 50));

    if (result.exitCode != 0 || result.stdout.toString().trim().isEmpty) {
      throw Exception(result.stderr.toString());
    }

    dynamic decoded = jsonDecode(result.stdout.toString());
    if (decoded is Map<String, dynamic> &&
        (decoded['formats'] == null || (decoded['formats'] as List).isEmpty) &&
        decoded['entries'] is List &&
        (decoded['entries'] as List).isNotEmpty) {
      decoded = (decoded['entries'] as List).first;
    }

    if (decoded is! Map<String, dynamic>) {
      throw Exception("Invalid media metadata response");
    }

    final id = (decoded['id'] ?? DateTime.now().millisecondsSinceEpoch).toString();
    final title = (decoded['title'] ?? decoded['fulltitle'] ?? 'Online Media').toString().trim();
    final author = (decoded['uploader'] ??
            decoded['channel'] ??
            decoded['creator'] ??
            detectPlatform(url))
        .toString()
        .trim();

    String thumbUrl = (decoded['thumbnail'] ?? '').toString();
    if (thumbUrl.isEmpty && decoded['thumbnails'] is List) {
      final thumbs = decoded['thumbnails'] as List;
      for (var i = thumbs.length - 1; i >= 0; i--) {
        final t = thumbs[i];
        if (t is Map && t['url'] != null && t['url'].toString().isNotEmpty) {
          thumbUrl = t['url'].toString();
          break;
        }
      }
    }

    final durationSec = (decoded['duration'] is num) ? (decoded['duration'] as num).round() : 0;
    final duration = Duration(seconds: durationSec);

    final formats = (decoded['formats'] is List) ? decoded['formats'] as List : const [];

    int bestAudioSize = 0;
    double bestAudioTbr = 0;
    final Map<int, ({int size, double tbr, bool hasAudio})> videoByHeight = {};

    for (final f in formats) {
      if (f is! Map) continue;
      final vcodec = (f['vcodec'] ?? 'none').toString();
      final acodec = (f['acodec'] ?? 'none').toString();
      final height = (f['height'] is num) ? (f['height'] as num).toInt() : 0;
      final sizeNum = f['filesize'] ?? f['filesize_approx'];
      final size = (sizeNum is num) ? sizeNum.toInt() : 0;
      final tbr = (f['tbr'] is num) ? (f['tbr'] as num).toDouble() : 0.0;

      if (vcodec == 'none' && acodec != 'none') {
        if (size > bestAudioSize) bestAudioSize = size;
        if (tbr > bestAudioTbr) bestAudioTbr = tbr;
      } else if (height >= 144 && vcodec != 'none') {
        final hasAudio = acodec != 'none';
        final existing = videoByHeight[height];
        if (existing == null ||
            size > existing.size ||
            (size == 0 && tbr > existing.tbr)) {
          videoByHeight[height] = (size: size, tbr: tbr, hasAudio: hasAudio);
        }
      }
    }

    if (bestAudioSize == 0 && bestAudioTbr > 0 && durationSec > 0) {
      bestAudioSize = ((bestAudioTbr * 1000 / 8) * durationSec).round();
    }

    final resolutions = <DownloadResolution>[];
    final heights = videoByHeight.keys.toList()..sort((a, b) => b.compareTo(a));

    for (final h in heights) {
      final info = videoByHeight[h]!;
      int estBytes = info.size;
      if (estBytes == 0 && info.tbr > 0 && durationSec > 0) {
        estBytes = ((info.tbr * 1000 / 8) * durationSec).round();
      }
      if (!info.hasAudio && estBytes > 0) {
        estBytes += bestAudioSize;
      }

      String label;
      String qualityLabel;
      if (h >= 2160) {
        label = "4K (2160p)";
        qualityLabel = "4K Ultra HD";
      } else if (h >= 1440) {
        label = "2K (1440p)";
        qualityLabel = "2K Quad HD";
      } else if (h >= 1080) {
        label = "1080p Full HD";
        qualityLabel = "1080p Full HD";
      } else if (h >= 720) {
        label = "720p HD";
        qualityLabel = "720p HD";
      } else {
        label = "${h}p";
        qualityLabel = "${h}p SD";
      }

      resolutions.add(DownloadResolution(
        label: label,
        height: h,
        qualityLabel: qualityLabel,
        approxSizeBytes: estBytes,
        isVideoOnly: !info.hasAudio,
      ));
    }

    if (resolutions.isEmpty) {
      resolutions.addAll([
        DownloadResolution(
          label: "Best Available",
          height: 0,
          qualityLabel: "Best Source Quality",
          approxSizeBytes: 0,
        ),
      ]);
    }

    return DownloadMetadata(
      id: id,
      title: title.isNotEmpty ? title : 'Online Media',
      author: author.isNotEmpty ? author : detectPlatform(url),
      thumbnailUrl: thumbUrl,
      duration: duration,
      sourceUrl: url,
      availableResolutions: resolutions,
    );
  }

  Future<DownloadMetadata> _fetchMetadataFallback(String url) async {
    if (url.contains('youtube.com') || url.contains('youtu.be')) {
      final videoId = VideoId(url);
      final video = await _yt.videos.get(videoId);
      final manifest = await _yt.videos.streamsClient.getManifest(videoId);

      final resolutions = <DownloadResolution>[];

      for (final stream in manifest.muxed) {
        resolutions.add(DownloadResolution(
          label: stream.qualityLabel,
          height: stream.videoResolution.height,
          qualityLabel: "${stream.qualityLabel} (Standard)",
          approxSizeBytes: stream.size.totalBytes,
          isVideoOnly: false,
        ));
      }

      for (final stream in manifest.videoOnly) {
        final h = stream.videoResolution.height;
        if (h >= 1080 && !resolutions.any((r) => r.height == h)) {
          String label = "${h}p";
          if (h >= 2160) {
            label = "4K (2160p)";
          } else if (h >= 1440) {
            label = "2K (1440p)";
          } else if (h >= 1080) {
            label = "1080p Full HD";
          }

          resolutions.add(DownloadResolution(
            label: label,
            height: h,
            qualityLabel: "$label (Ultra Crisp)",
            approxSizeBytes: stream.size.totalBytes +
                (manifest.audioOnly.isNotEmpty
                    ? manifest.audioOnly.withHighestBitrate().size.totalBytes
                    : 0),
            isVideoOnly: true,
          ));
        }
      }

      resolutions.sort((a, b) => b.height.compareTo(a.height));

      return DownloadMetadata(
        id: video.id.value,
        title: video.title,
        author: video.author,
        thumbnailUrl: video.thumbnails.highResUrl,
        duration: video.duration ?? const Duration(minutes: 3, seconds: 45),
        sourceUrl: url,
        availableResolutions: resolutions.isNotEmpty
            ? resolutions
            : [
                DownloadResolution(label: "1080p Full HD", height: 1080, qualityLabel: "1080p 60fps", approxSizeBytes: 85 * 1024 * 1024),
                DownloadResolution(label: "720p HD", height: 720, qualityLabel: "720p HD", approxSizeBytes: 42 * 1024 * 1024),
                DownloadResolution(label: "480p", height: 480, qualityLabel: "480p SD", approxSizeBytes: 20 * 1024 * 1024),
              ],
      );
    }

    final title = url.split('/').last.split('?').first;
    return DownloadMetadata(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title.isNotEmpty ? title : "Online Web Stream",
      author: detectPlatform(url),
      thumbnailUrl: "",
      duration: const Duration(minutes: 4, seconds: 20),
      sourceUrl: url,
      availableResolutions: [
        DownloadResolution(label: "4K (2160p)", height: 2160, qualityLabel: "4K Ultra HD", approxSizeBytes: 320 * 1024 * 1024),
        DownloadResolution(label: "1080p Full HD", height: 1080, qualityLabel: "1080p HD", approxSizeBytes: 95 * 1024 * 1024),
        DownloadResolution(label: "720p HD", height: 720, qualityLabel: "720p Standard", approxSizeBytes: 48 * 1024 * 1024),
        DownloadResolution(label: "480p", height: 480, qualityLabel: "480p SD", approxSizeBytes: 22 * 1024 * 1024),
      ],
    );
  }

  // 2. Start Download Process
  Future<void> startDownload() async {
    if (_currentMetadata == null || _selectedResolution == null) return;

    final metadata = _currentMetadata!;
    final resolution = _selectedResolution!;
    final format = _selectedFormat;

    final downloadId = "dl_${DateTime.now().millisecondsSinceEpoch}";
    final download = ActiveDownload(
      id: downloadId,
      metadata: metadata,
      format: format,
      resolution: resolution,
      totalBytes: resolution.approxSizeBytes,
      status: DownloadStatus.downloading,
    );

    _activeDownloads.insert(0, download);
    _currentMetadata = null;
    notifyListeners();

    _runDownloadWorker(download);
  }

  Future<Directory> _getDestinationDirectory(DownloadFormat format) async {
    if (!kIsWeb && Platform.isAndroid) {
      final publicRoot = Directory('/storage/emulated/0');
      if (await publicRoot.exists()) {
        final folderName = format == DownloadFormat.audioMp3 ? 'Music' : 'Movies';
        final galleryDir = Directory('/storage/emulated/0/$folderName/FEPlayer');
        try {
          if (!await galleryDir.exists()) {
            await galleryDir.create(recursive: true);
          }
          return galleryDir;
        } catch (_) {
          final downloadDir = Directory('/storage/emulated/0/Download/FEPlayer');
          if (!await downloadDir.exists()) {
            await downloadDir.create(recursive: true);
          }
          return downloadDir;
        }
      }
    }

    final docs = await getApplicationDocumentsDirectory();
    final targetDir = Directory('${docs.path}${Platform.pathSeparator}FEPlayer_Media');
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    return targetDir;
  }

  String _sanitizeFilename(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'FE_Media_${DateTime.now().millisecondsSinceEpoch}';
    return cleaned.length > 75 ? cleaned.substring(0, 75).trim() : cleaned;
  }

  Future<void> _runDownloadWorker(ActiveDownload item) async {
    final engineExe = _resolveStreamEnginePath();
    if (engineExe != null) {
      await _runEngineDownload(engineExe, item);
    } else {
      await _runHttpFallbackDownload(item);
    }
  }

  Future<({int exitCode, String stderrText, String? resolvedPath})> _invokeEngineDownload({
    required String engineExe,
    required ActiveDownload item,
    required Directory targetDir,
    required String baseName,
    required String? jsRuntime,
    required bool fallbackMode,
  }) async {
    final engineDir = File(engineExe).parent.path;
    final args = <String>[
      '--no-playlist',
      '--no-warnings',
      '--no-check-certificates',
      '--continue',
      '--windows-filenames',
      '--retries',
      '10',
      '--fragment-retries',
      '10',
      '--extractor-retries',
      '5',
      '--retry-sleep',
      '2',
      '-N',
      '2',
      '--encoding',
      'utf-8',
      '--newline',
      '--progress',
      '--progress-delta',
      '0.25',
      '--ffmpeg-location',
      engineDir,
      if (jsRuntime != null) ...['--js-runtimes', 'quickjs:$jsRuntime'],
      if (fallbackMode) '--force-ipv4',
      '--progress-template',
      'download:FEPROG|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|%(progress.total_bytes_estimate)s|%(progress.speed)s',
      '--progress-template',
      'postprocess:FEMERGE|%(progress.status)s',
      '-o',
      '${targetDir.path}${Platform.pathSeparator}$baseName.%(ext)s',
    ];

    if (item.format == DownloadFormat.audioMp3) {
      args.addAll([
        '-f',
        'bestaudio/best',
        '-x',
        '--audio-format',
        'mp3',
        '--audio-quality',
        '0',
      ]);
    } else {
      final h = item.resolution.height;
      final formatSelector = h > 0
          ? 'bv*[height<=$h]+ba/bv*+ba/b[height<=$h]/b/best'
          : 'bv*+ba/b/best';
      args.addAll([
        '-f',
        formatSelector,
        '--merge-output-format',
        'mp4/mkv',
      ]);
    }

    args.add(item.metadata.sourceUrl);

    final process = await Process.start(
      engineExe,
      args,
      runInShell: false,
      environment: _engineEnvironment,
    );
    _activeProcesses[item.id] = process;

    var lastUiUpdate = DateTime.now().subtract(const Duration(milliseconds: 500));
    var streamOffsetBytes = 0;
    var lastStreamDlBytes = 0;
    var lastStreamTotalBytes = 0;
    String? resolvedFinalPath;

    void handleEngineLine(String line) {
      final trimmed = line.trim();
      if (trimmed.startsWith('FEPROG|')) {
        final parts = trimmed.split('|');
        if (parts.length >= 5) {
          final dlBytes = double.tryParse(parts[1])?.round() ?? 0;
          final parsedTotal =
              double.tryParse(parts[2])?.round() ?? double.tryParse(parts[3])?.round() ?? 0;
          final speed = double.tryParse(parts[4]) ?? 0.0;

          // Detect transition from video stream to audio stream so progress stays monotonic
          if (lastStreamDlBytes > 4096 && dlBytes < (lastStreamDlBytes ~/ 2)) {
            streamOffsetBytes +=
                lastStreamTotalBytes > lastStreamDlBytes ? lastStreamTotalBytes : lastStreamDlBytes;
            lastStreamTotalBytes = 0;
          }
          lastStreamDlBytes = dlBytes;
          if (parsedTotal > 0) {
            lastStreamTotalBytes = parsedTotal;
          }

          final combinedDl = streamOffsetBytes + dlBytes;
          item.downloadedBytes = combinedDl;

          final estimatedCombinedTotal = streamOffsetBytes + lastStreamTotalBytes;
          if (estimatedCombinedTotal > item.totalBytes) {
            item.totalBytes = estimatedCombinedTotal;
          } else if (streamOffsetBytes == 0 &&
              parsedTotal > 0 &&
              item.totalBytes <= 0) {
            item.totalBytes = parsedTotal;
          }

          item.speedBytesPerSec = speed;
          if (item.totalBytes > 0) {
            item.progress = (item.downloadedBytes / item.totalBytes).clamp(0.0, 0.99);
          } else if (combinedDl > 0) {
            // Smooth indeterminate-like progress when total size isn't exposed by host
            item.progress = (0.1 + 0.8 * (1 - 1 / (1 + combinedDl / (10 * 1024 * 1024))))
                .clamp(0.05, 0.9);
          }

          final now = DateTime.now();
          if (now.difference(lastUiUpdate).inMilliseconds >= 180) {
            lastUiUpdate = now;
            notifyListeners();
          }
        }
      } else if (trimmed.startsWith('FEMERGE|')) {
        if (item.status != DownloadStatus.merging) {
          item.status = DownloadStatus.merging;
          item.speedBytesPerSec = 0;
          notifyListeners();
        }
      } else if (trimmed.startsWith('[Merger] Merging formats into "') ||
          trimmed.startsWith('[ExtractAudio] Destination:')) {
        final firstQuote = trimmed.indexOf('"');
        final lastQuote = trimmed.lastIndexOf('"');
        if (firstQuote != -1 && lastQuote > firstQuote) {
          resolvedFinalPath = trimmed.substring(firstQuote + 1, lastQuote);
        } else if (trimmed.startsWith('[ExtractAudio] Destination:')) {
          resolvedFinalPath =
              trimmed.substring('[ExtractAudio] Destination:'.length).trim();
        }
        if (item.status != DownloadStatus.merging) {
          item.status = DownloadStatus.merging;
          item.speedBytesPerSec = 0;
          notifyListeners();
        }
      } else if (trimmed.startsWith('[download] Destination:')) {
        final dest = trimmed.substring('[download] Destination:'.length).trim();
        if (dest.isNotEmpty) {
          resolvedFinalPath ??= dest;
        }
      }
    }

    const utf8Safe = Utf8Decoder(allowMalformed: true);
    final stdoutDone = process.stdout
        .transform(utf8Safe)
        .transform(const LineSplitter())
        .listen(handleEngineLine)
        .asFuture<void>();

    final stderrBuf = StringBuffer();
    final stderrDone = process.stderr
        .transform(utf8Safe)
        .transform(const LineSplitter())
        .listen((line) {
      final trimmed = line.trim();
      if (trimmed.startsWith('FEMERGE|') ||
          trimmed.startsWith('FEPROG|')) {
        handleEngineLine(trimmed);
      } else {
        stderrBuf.writeln(line);
      }
    }).asFuture<void>();

    final exitCode = await process.exitCode;
    await Future.wait([stdoutDone, stderrDone]);
    _activeProcesses.remove(item.id);
    return (
      exitCode: exitCode,
      stderrText: stderrBuf.toString(),
      resolvedPath: resolvedFinalPath,
    );
  }

  static final RegExp _intermediateFormatPattern =
      RegExp(r'\.f[0-9]{1,5}(-[0-9]+)?\.[^.]+$');

  bool _isIntermediateStreamFile(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith('.part') ||
        lower.endsWith('.ytdl') ||
        lower.endsWith('.temp') ||
        _intermediateFormatPattern.hasMatch(lower);
  }

  Future<String?> _locateFinalOutputFile(
      Directory targetDir, String baseName, String ext, String? resolvedPath) async {
    if (resolvedPath != null &&
        !_isIntermediateStreamFile(resolvedPath) &&
        await File(resolvedPath).exists()) {
      return resolvedPath;
    }
    for (final candidateExt in [ext, 'mp4', 'mkv', 'webm', 'mov', 'mp3', 'm4a']) {
      final p = "${targetDir.path}${Platform.pathSeparator}$baseName.$candidateExt";
      if (await File(p).exists()) {
        return p;
      }
    }
    try {
      await for (final entity in targetDir.list(followLinks: false)) {
        if (entity is File) {
          final name = entity.path.split(Platform.pathSeparator).last;
          if (name.startsWith('$baseName.') && !_isIntermediateStreamFile(name)) {
            return entity.path;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _cleanupIntermediateStreams(
      Directory targetDir, String baseName, String keepPath) async {
    try {
      await for (final entity in targetDir.list(followLinks: false)) {
        if (entity is File && entity.path != keepPath) {
          final name = entity.path.split(Platform.pathSeparator).last;
          if (name.startsWith('$baseName.') && _isIntermediateStreamFile(name)) {
            await entity.delete();
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _runEngineDownload(String engineExe, ActiveDownload item) async {
    try {
      final targetDir = await _getDestinationDirectory(item.format);
      final ext = item.format == DownloadFormat.audioMp3 ? 'mp3' : 'mp4';
      String baseName;
      if (item.savePath != null) {
        final existingName = item.savePath!.split(Platform.pathSeparator).last;
        final dot = existingName.lastIndexOf('.');
        baseName = dot > 0 ? existingName.substring(0, dot) : existingName;
      } else {
        final sanitizedTitle = _sanitizeFilename(item.metadata.title);
        final qualityTag = _sanitizeFilename(item.resolution.label);
        final rawStem = "${sanitizedTitle}_$qualityTag";
        baseName = rawStem;
        var suffix = 2;
        while (await File("${targetDir.path}${Platform.pathSeparator}$baseName.$ext").exists() ||
            await File("${targetDir.path}${Platform.pathSeparator}$baseName.mkv").exists() ||
            await File("${targetDir.path}${Platform.pathSeparator}$baseName.webm").exists()) {
          baseName = "${rawStem}_$suffix";
          suffix++;
        }
        item.savePath = "${targetDir.path}${Platform.pathSeparator}$baseName.$ext";
      }

      final jsRuntime = _resolveJsRuntimePath(engineExe);

      var run = await _invokeEngineDownload(
        engineExe: engineExe,
        item: item,
        targetDir: targetDir,
        baseName: baseName,
        jsRuntime: jsRuntime,
        fallbackMode: false,
      );

      if (item.status == DownloadStatus.paused || item.status == DownloadStatus.failed) {
        return;
      }

      if (run.exitCode != 0) {
        debugPrint("Primary stream attempt failed (${run.exitCode}), retrying resilient fallback...");
        item.status = DownloadStatus.downloading;
        item.speedBytesPerSec = 0;
        notifyListeners();

        run = await _invokeEngineDownload(
          engineExe: engineExe,
          item: item,
          targetDir: targetDir,
          baseName: baseName,
          jsRuntime: jsRuntime,
          fallbackMode: true,
        );

        if (item.status == DownloadStatus.paused || item.status == DownloadStatus.failed) {
          return;
        }
      }

      if (run.exitCode != 0) {
        throw Exception(run.stderrText);
      }

      final finalPath = await _locateFinalOutputFile(
        targetDir,
        baseName,
        ext,
        run.resolvedPath,
      );
      if (finalPath == null) {
        throw Exception("Output file missing after processing");
      }

      await _cleanupIntermediateStreams(targetDir, baseName, finalPath);
      item.savePath = finalPath;
      item.status = DownloadStatus.completed;
      item.progress = 1.0;
      item.speedBytesPerSec = 0;
      _activeDownloads.remove(item);
      _completedDownloads.insert(0, item);
      notifyListeners();

      triggerIslandToast("Saved to FE Library");
      if (onDownloadComplete != null) {
        onDownloadComplete!(finalPath, item.metadata.title);
      }
    } catch (e) {
      _activeProcesses.remove(item.id);
      if (item.status == DownloadStatus.paused || item.status == DownloadStatus.failed) {
        return;
      }
      item.status = DownloadStatus.failed;
      item.errorMessage = _sanitizeErrorMessage(e.toString());
      item.speedBytesPerSec = 0;
      debugPrint("Engine download failure: $e");
      notifyListeners();
    }
  }

  // Fallback pure-Dart downloader for non-Windows platforms
  Future<void> _runHttpFallbackDownload(ActiveDownload item) async {
    try {
      final targetDir = await _getDestinationDirectory(item.format);
      final sanitizedTitle = _sanitizeFilename(item.metadata.title);
      final ext = item.format == DownloadFormat.audioMp3 ? 'mp3' : 'mp4';
      final fileName = "${sanitizedTitle}_${_sanitizeFilename(item.resolution.label)}.$ext";
      final filePath = "${targetDir.path}${Platform.pathSeparator}$fileName";
      item.savePath = filePath;

      final isYouTube = item.metadata.sourceUrl.contains('youtube.com') ||
          item.metadata.sourceUrl.contains('youtu.be');

      final httpClient = HttpClient()
        ..idleTimeout = const Duration(seconds: 30)
        ..connectionTimeout = const Duration(seconds: 20);

      int retries = 0;
      const maxRetries = 5;
      var file = File(filePath);

      int startByte = 0;
      if (await file.exists()) {
        startByte = await file.length();
        item.downloadedBytes = startByte;
      }

      var lastUiUpdateTime = DateTime.now();
      var lastUiBytes = startByte;

      while (item.downloadedBytes < item.totalBytes && retries < maxRetries) {
        if (item.status == DownloadStatus.failed) break;

        while (item.status == DownloadStatus.paused) {
          await Future.delayed(const Duration(milliseconds: 300));
        }

        try {
          Uri streamUri;
          if (isYouTube) {
            final videoId = VideoId(item.metadata.sourceUrl);
            final manifest = await _yt.videos.streamsClient.getManifest(videoId);
            StreamInfo streamInfo;

            if (item.format == DownloadFormat.audioMp3) {
              streamInfo = manifest.audioOnly.withHighestBitrate();
            } else {
              final muxed = manifest.muxed.where((s) => s.videoResolution.height == item.resolution.height);
              if (muxed.isNotEmpty) {
                streamInfo = muxed.first;
              } else {
                final videoOnly = manifest.videoOnly.where((s) => s.videoResolution.height == item.resolution.height);
                streamInfo = videoOnly.isNotEmpty ? videoOnly.first : manifest.muxed.withHighestBitrate();
              }
            }

            streamUri = streamInfo.url;
            item.totalBytes = streamInfo.size.totalBytes;
          } else {
            streamUri = Uri.parse(item.metadata.sourceUrl);
          }

          final request = await httpClient.getUrl(streamUri);
          if (item.downloadedBytes > 0) {
            request.headers.set('Range', 'bytes=${item.downloadedBytes}-');
          }
          request.headers.set('User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36');

          final response = await request.close();

          if (response.statusCode != HttpStatus.ok &&
              response.statusCode != HttpStatus.partialContent) {
            throw HttpException("HTTP ${response.statusCode}: ${response.reasonPhrase}");
          }

          if (item.totalBytes == 0 || item.totalBytes == item.resolution.approxSizeBytes) {
            final contentLen = response.contentLength;
            if (contentLen > 0) {
              item.totalBytes = item.downloadedBytes + contentLen;
            }
          }

          final output = file.openWrite(mode: FileMode.append);
          final buffer = BytesBuilder(copy: false);
          const flushThreshold = 512 * 1024;

          await for (final chunk in response) {
            if (item.status == DownloadStatus.failed) {
              await output.close();
              return;
            }
            while (item.status == DownloadStatus.paused) {
              await Future.delayed(const Duration(milliseconds: 300));
            }

            buffer.add(chunk);
            item.downloadedBytes += chunk.length;
            item.progress = (item.downloadedBytes / (item.totalBytes > 0 ? item.totalBytes : 1)).clamp(0.0, 1.0);

            if (buffer.length >= flushThreshold) {
              output.add(buffer.takeBytes());
            }

            final now = DateTime.now();
            final diff = now.difference(lastUiUpdateTime).inMilliseconds;
            if (diff >= 300) {
              final bytesDiff = item.downloadedBytes - lastUiBytes;
              item.speedBytesPerSec = (bytesDiff / (diff / 1000.0));
              lastUiUpdateTime = now;
              lastUiBytes = item.downloadedBytes;
              notifyListeners();
            }
          }

          if (buffer.isNotEmpty) {
            output.add(buffer.takeBytes());
          }
          await output.flush();
          await output.close();

          if (item.downloadedBytes >= item.totalBytes) {
            break;
          }
        } catch (err) {
          retries++;
          debugPrint("Stream chunk error (Attempt $retries/$maxRetries): $err");
          if (retries >= maxRetries) {
            rethrow;
          }
          await Future.delayed(Duration(milliseconds: 1000 * retries));
        }
      }

      if (item.status != DownloadStatus.failed) {
        item.status = DownloadStatus.completed;
        item.progress = 1.0;
        _activeDownloads.remove(item);
        _completedDownloads.insert(0, item);
        notifyListeners();

        if (!kIsWeb && Platform.isAndroid) {
          try {
            await _mediaScannerChannel.invokeMethod('scanFile', {'path': filePath});
          } catch (e) {
            debugPrint("MediaStore scan trigger error: $e");
          }
        }

        triggerIslandToast(
          !kIsWeb && Platform.isAndroid
              ? "Saved to Phone Gallery & FE Library"
              : "Saved to FE Library",
        );

        if (onDownloadComplete != null) {
          onDownloadComplete!(filePath, item.metadata.title);
        }
      }
    } catch (e) {
      item.status = DownloadStatus.failed;
      item.errorMessage = "Download interrupted. Please try again.";
      debugPrint("Download failure: $e");
      notifyListeners();
    }
  }

  void pauseDownload(ActiveDownload item) {
    item.status = DownloadStatus.paused;
    item.speedBytesPerSec = 0;
    final proc = _activeProcesses.remove(item.id);
    proc?.kill();
    notifyListeners();
  }

  void resumeDownload(ActiveDownload item) {
    item.status = DownloadStatus.downloading;
    item.errorMessage = null;
    notifyListeners();
    _runDownloadWorker(item);
  }

  void cancelDownload(ActiveDownload item) {
    item.status = DownloadStatus.failed;
    final proc = _activeProcesses.remove(item.id);
    proc?.kill();
    _activeDownloads.remove(item);
    notifyListeners();
  }

  void triggerIslandToast(String message) {
    _toastMessage = message;
    _showToast = true;
    notifyListeners();

    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(seconds: 4), () {
      _showToast = false;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    for (final proc in _activeProcesses.values) {
      proc.kill();
    }
    _activeProcesses.clear();
    _yt.close();
    _toastTimer?.cancel();
    super.dispose();
  }
}
