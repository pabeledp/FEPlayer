class MediaFormats {
  static const List<String> videoExtensions = [
    'mp4',
    'mkv',
    'mov',
    'webm',
    'avi',
    'flv',
    'wmv',
    'm4v',
    'ts',
    'm2ts',
    'mts',
    'mpg',
    'mpeg',
    '3gp',
    '3g2',
    'vob',
    'ogv',
    'divx',
    'asf',
    'rmvb',
  ];

  static const List<String> audioExtensions = [
    'mp3',
    'm4a',
    'wav',
    'flac',
    'aac',
    'ogg',
    'opus',
    'wma',
    'alac',
    'aiff',
    'aif',
    'ape',
    'wv',
    'amr',
  ];

  static const List<String> allExtensions = [
    ...videoExtensions,
    ...audioExtensions,
  ];

  static String extensionOf(String pathOrUrl) {
    final clean = pathOrUrl.split('?').first.split('#').first.toLowerCase();
    final dot = clean.lastIndexOf('.');
    if (dot < 0 || dot == clean.length - 1) return '';
    return clean.substring(dot + 1);
  }

  static bool isVideoPath(String pathOrUrl) =>
      videoExtensions.contains(extensionOf(pathOrUrl));

  static bool isAudioPath(String pathOrUrl) =>
      audioExtensions.contains(extensionOf(pathOrUrl));

  static bool isMovPath(String pathOrUrl) => extensionOf(pathOrUrl) == 'mov';
}
