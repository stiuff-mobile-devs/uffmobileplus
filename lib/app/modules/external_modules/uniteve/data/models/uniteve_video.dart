/// Um vídeo público de uma playlist da UniTV.
class UniteveVideo {
  final String videoId;
  final String title;
  final String thumbnailUrl;
  final DateTime publishedAt;

  const UniteveVideo({
    required this.videoId,
    required this.title,
    required this.thumbnailUrl,
    required this.publishedAt,
  });

  Map<String, dynamic> toMap() => {
    'videoId': videoId,
    'title': title,
    'thumbnailUrl': thumbnailUrl,
    'publishedAt': publishedAt.toIso8601String(),
  };

  /// `null` se faltar o vídeo ou a capa (dado salvo incompleto).
  static UniteveVideo? fromMap(Map map) {
    final videoId = map['videoId']?.toString() ?? '';
    final thumbnailUrl = map['thumbnailUrl']?.toString() ?? '';
    if (videoId.isEmpty || thumbnailUrl.isEmpty) return null;
    return UniteveVideo(
      videoId: videoId,
      title: map['title']?.toString() ?? '',
      thumbnailUrl: thumbnailUrl,
      publishedAt:
          DateTime.tryParse(map['publishedAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
