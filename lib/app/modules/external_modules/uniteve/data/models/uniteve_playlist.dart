import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_video.dart';

/// Uma playlist do canal da UniTV com os vídeos mais recentes.
class UnitevePlaylist {
  final String id;
  final String title;
  final String description;
  final List<UniteveVideo> videos;

  const UnitevePlaylist({
    required this.id,
    required this.title,
    this.description = '',
    this.videos = const [],
  });

  /// Data do vídeo mais novo (ordena as playlists na tela).
  DateTime get latestAt => videos.isEmpty
      ? DateTime.fromMillisecondsSinceEpoch(0)
      : videos
            .map((v) => v.publishedAt)
            .reduce((a, b) => a.isAfter(b) ? a : b);

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'description': description,
    'videos': [for (final v in videos) v.toMap()],
  };

  /// `null` se faltar o id (dado salvo incompleto).
  static UnitevePlaylist? fromMap(Map map) {
    final id = map['id']?.toString() ?? '';
    if (id.isEmpty) return null;
    final rawVideos = map['videos'];
    return UnitevePlaylist(
      id: id,
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      videos: rawVideos is List
          ? rawVideos
                .whereType<Map>()
                .map(UniteveVideo.fromMap)
                .whereType<UniteveVideo>()
                .toList()
          : const [],
    );
  }
}

/// O que a tela da UniTV e a Home mostram: as playlists e de quando são.
class UniteveCatalog {
  final List<UnitevePlaylist> playlists;

  /// Quando foram buscadas no YouTube (`null` = nunca).
  final DateTime? updatedAt;

  /// A busca no YouTube falhou e isto é o que estava salvo no aparelho.
  final bool failed;

  const UniteveCatalog({
    this.playlists = const [],
    this.updatedAt,
    this.failed = false,
  });

  bool get isEmpty => playlists.isEmpty;
}
