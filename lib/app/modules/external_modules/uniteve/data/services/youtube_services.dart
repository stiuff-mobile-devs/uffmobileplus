import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uffmobileplus/app/config/secrets.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_playlist.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_video.dart';

const uniteveChannelID = 'UCKEYaoGb16c-ZJZKxA2ND6A';

/// Erro devolvido pela YouTube Data API (ex.: `quotaExceeded` quando a cota
/// diária da chave acaba). Não leva URL nem chave na mensagem.
class YoutubeApiException implements Exception {
  final int statusCode;

  /// Motivo da API (ex.: `quotaExceeded`, `playlistNotFound`), se veio.
  final String? reason;

  const YoutubeApiException(this.statusCode, this.reason);

  bool get isQuotaExceeded =>
      reason == 'quotaExceeded' || reason == 'rateLimitExceeded';

  @override
  String toString() => 'YoutubeApiException($statusCode, ${reason ?? '-'})';
}

/// Acesso HTTP à YouTube Data API para o canal da UniTV.
///
/// Cada chamada gasta 1 unidade da cota diária da chave (as miniaturas e a
/// abertura dos vídeos não gastam). Uma busca completa custa 2 + 1 por
/// playlist; quem chama deve guardar o resultado (ver `UniteveRepository`).
class YoutubeService {
  YoutubeService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? Secrets.apiKey;

  static final YoutubeService instance = YoutubeService();

  static const String _baseUrl = 'youtube.googleapis.com';
  static const Duration _timeout = Duration(seconds: 15);

  /// Quantos vídeos de cada playlist são buscados.
  static const int videosPerPlaylist = 3;

  final http.Client _client;
  final String _apiKey;

  /// GET na API; lança [YoutubeApiException] quando a resposta é um erro.
  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> parameters,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$path', {
      ...parameters,
      'key': _apiKey,
    });
    final response = await _client.get(uri).timeout(_timeout);

    Object? body;
    try {
      body = json.decode(response.body);
    } on FormatException {
      body = null;
    }
    final map = body is Map<String, dynamic> ? body : null;
    final error = map?['error'];
    if (response.statusCode != 200 || map == null || error != null) {
      throw YoutubeApiException(response.statusCode, _reason(error));
    }
    return map;
  }

  static String? _reason(Object? error) {
    if (error is! Map) return null;
    final errors = error['errors'];
    if (errors is List && errors.isNotEmpty && errors.first is Map) {
      return (errors.first as Map)['reason']?.toString();
    }
    return error['status']?.toString();
  }

  static List<Map> _items(Map<String, dynamic> response) {
    final items = response['items'];
    return items is List ? items.whereType<Map>().toList() : const [];
  }

  /// Ids das playlists que aparecem nas seções do canal (sem repetidos).
  /// Seções sem playlist (ex.: de canais) são ignoradas.
  Future<List<String>> getChannelSectionPlaylists() async {
    final response = await _get('channelSections', {
      'part': 'contentDetails',
      'channelId': uniteveChannelID,
    });
    final ids = <String>[];
    for (final section in _items(response)) {
      final details = section['contentDetails'];
      final playlists = details is Map ? details['playlists'] : null;
      if (playlists is List && playlists.isNotEmpty) {
        final id = playlists.first?.toString() ?? '';
        if (id.isNotEmpty && !ids.contains(id)) ids.add(id);
      }
    }
    return ids;
  }

  /// Título e descrição das playlists [ids], numa chamada só (até 50).
  Future<Map<String, ({String title, String description})>> getPlaylistsInfo(
    List<String> ids,
  ) async {
    if (ids.isEmpty) return const {};
    final response = await _get('playlists', {
      'part': 'snippet',
      'id': ids.take(50).join(','),
      'maxResults': '50',
    });
    return {
      for (final item in _items(response))
        if ((item['id']?.toString() ?? '').isNotEmpty)
          item['id'].toString(): (
            title: _snippet(item)['title']?.toString() ?? '',
            description: _snippet(item)['description']?.toString() ?? '',
          ),
    };
  }

  /// Vídeos públicos mais recentes da playlist [playlistId]. Privados,
  /// excluídos e sem capa ficam de fora.
  Future<List<UniteveVideo>> getPlaylistVideos(String playlistId) async {
    final response = await _get('playlistItems', {
      'part': 'snippet,status',
      'playlistId': playlistId,
      'maxResults': '$videosPerPlaylist',
    });
    final videos = <UniteveVideo>[];
    for (final item in _items(response)) {
      final status = item['status'];
      if (status is Map && status['privacyStatus'] == 'private') continue;
      final snippet = _snippet(item);
      final resource = snippet['resourceId'];
      final videoId = resource is Map
          ? resource['videoId']?.toString() ?? ''
          : '';
      final thumbnailUrl = _thumbnailUrl(snippet['thumbnails']);
      if (videoId.isEmpty || thumbnailUrl == null) continue;
      videos.add(
        UniteveVideo(
          videoId: videoId,
          title: snippet['title']?.toString() ?? '',
          thumbnailUrl: thumbnailUrl,
          publishedAt:
              DateTime.tryParse(snippet['publishedAt']?.toString() ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
        ),
      );
    }
    return videos;
  }

  /// Busca completa: seções → playlists → vídeos. Playlists sem vídeo
  /// público ficam de fora. Uma playlist com erro próprio (ex.: removida) é
  /// pulada; cota estourada ou falta de rede derrubam a busca inteira.
  Future<List<UnitevePlaylist>> fetchCatalog() async {
    final ids = await getChannelSectionPlaylists();
    final info = await getPlaylistsInfo(ids);

    final playlists = await Future.wait(
      ids.map((id) async {
        try {
          final videos = await getPlaylistVideos(id);
          return UnitevePlaylist(
            id: id,
            title: info[id]?.title ?? '',
            description: info[id]?.description ?? '',
            videos: videos,
          );
        } on YoutubeApiException catch (e) {
          if (e.isQuotaExceeded || e.statusCode >= 500) rethrow;
          return null;
        }
      }),
    );

    return playlists
        .whereType<UnitevePlaylist>()
        .where((p) => p.videos.isNotEmpty)
        .toList()
      ..sort((a, b) => b.latestAt.compareTo(a.latestAt));
  }

  static Map _snippet(Map item) {
    final snippet = item['snippet'];
    return snippet is Map ? snippet : const {};
  }

  static String? _thumbnailUrl(Object? thumbnails) {
    if (thumbnails is! Map) return null;
    for (final size in ['standard', 'high', 'medium', 'default']) {
      final thumb = thumbnails[size];
      final url = thumb is Map ? thumb['url']?.toString() : null;
      if (url != null && url.isNotEmpty) return url;
    }
    return null;
  }
}
