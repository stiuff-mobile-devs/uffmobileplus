import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_playlist.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_video.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/provider/uniteve_cache_provider.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/repository/uniteve_repository.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/services/youtube_services.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

final _quotaError = {
  'error': {
    'code': 403,
    'message': 'quota',
    'errors': [
      {'reason': 'quotaExceeded'},
    ],
  },
};

Map<String, dynamic> _item(String videoId, String date, {String? privacy}) => {
  'snippet': {
    'title': 'Vídeo $videoId',
    'publishedAt': date,
    'resourceId': {'videoId': videoId},
    'thumbnails': {
      'high': {'url': 'https://i.ytimg.com/$videoId.jpg'},
    },
  },
  'status': {'privacyStatus': privacy ?? 'public'},
};

/// Responde como a API do YouTube, por endpoint.
http.Client _api(Map<String, http.Response Function(Uri)> routes) =>
    MockClient((request) async {
      final path = request.url.pathSegments.last;
      final handler = routes[path];
      if (handler == null) return http.Response('not found', 404);
      return handler(request.url);
    });

final _video = UniteveVideo(
  videoId: 'v1',
  title: 'Vídeo',
  thumbnailUrl: 'https://i.ytimg.com/v1.jpg',
  publishedAt: DateTime(2026, 11, 1),
);

final _playlist = UnitevePlaylist(id: 'p1', title: 'Playlist', videos: [_video]);

class _FakeCache implements UniteveCacheProvider {
  _FakeCache([this.saved = const UniteveCatalog()]);

  UniteveCatalog saved;
  int saves = 0;

  @override
  Future<UniteveCatalog> read() async => saved;

  @override
  Future<void> save(List<UnitevePlaylist> playlists, DateTime updatedAt) async {
    saves++;
    saved = UniteveCatalog(playlists: playlists, updatedAt: updatedAt);
  }
}

class _FakeYoutube implements YoutubeService {
  _FakeYoutube(this.onFetch);

  Future<List<UnitevePlaylist>> Function() onFetch;
  int calls = 0;

  @override
  Future<List<UnitevePlaylist>> fetchCatalog() {
    calls++;
    return onFetch();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('YoutubeService', () {
    test('cota estourada vira YoutubeApiException, não Null check', () async {
      final service = YoutubeService(
        apiKey: 'k',
        client: _api({'channelSections': (_) => _json(_quotaError, 403)}),
      );

      await expectLater(
        service.getChannelSectionPlaylists(),
        throwsA(
          isA<YoutubeApiException>()
              .having((e) => e.statusCode, 'status', 403)
              .having((e) => e.isQuotaExceeded, 'cota', isTrue),
        ),
      );
    });

    test('a mensagem do erro não leva a chave da API', () async {
      final service = YoutubeService(
        apiKey: 'CHAVE-SECRETA',
        client: _api({'channelSections': (_) => _json(_quotaError, 403)}),
      );
      try {
        await service.getChannelSectionPlaylists();
        fail('deveria lançar');
      } catch (e) {
        expect(e.toString(), isNot(contains('CHAVE-SECRETA')));
      }
    });

    test('ignora seções sem playlist e playlists repetidas', () async {
      final service = YoutubeService(
        apiKey: 'k',
        client: _api({
          'channelSections': (_) => _json({
            'items': [
              {
                'contentDetails': {
                  'playlists': ['p1'],
                },
              },
              {
                'contentDetails': {
                  'channels': ['c1'],
                },
              },
              {'snippet': {}},
              {
                'contentDetails': {
                  'playlists': ['p1'],
                },
              },
              {
                'contentDetails': {
                  'playlists': ['p2'],
                },
              },
            ],
          }),
        }),
      );

      expect(await service.getChannelSectionPlaylists(), ['p1', 'p2']);
    });

    test('busca completa: tira privados e playlists vazias, ordena por '
        'vídeo mais novo e busca as playlists numa chamada só', () async {
      var playlistsCalls = 0;
      final service = YoutubeService(
        apiKey: 'k',
        client: _api({
          'channelSections': (_) => _json({
            'items': [
              for (final id in ['antiga', 'nova', 'vazia'])
                {
                  'contentDetails': {
                    'playlists': [id],
                  },
                },
            ],
          }),
          'playlists': (uri) {
            playlistsCalls++;
            expect(uri.queryParameters['id'], 'antiga,nova,vazia');
            return _json({
              'items': [
                {
                  'id': 'antiga',
                  'snippet': {'title': 'Antiga', 'description': 'desc'},
                },
                {
                  'id': 'nova',
                  'snippet': {'title': 'Nova'},
                },
              ],
            });
          },
          'playlistItems': (uri) {
            switch (uri.queryParameters['playlistId']) {
              case 'antiga':
                return _json({
                  'items': [_item('a1', '2025-01-01T00:00:00Z')],
                });
              case 'nova':
                return _json({
                  'items': [
                    _item('n1', '2026-11-01T00:00:00Z'),
                    _item('n2', '2026-11-02T00:00:00Z', privacy: 'private'),
                    {'snippet': {'title': 'Deleted video'}},
                  ],
                });
              default:
                return _json({'items': []});
            }
          },
        }),
      );

      final catalog = await service.fetchCatalog();

      expect(catalog.map((p) => p.id), ['nova', 'antiga']);
      expect(catalog.first.videos.map((v) => v.videoId), ['n1']);
      expect(catalog.last.description, 'desc');
      expect(playlistsCalls, 1);
    });

    test('cota estourada no meio da busca derruba a busca inteira', () async {
      final service = YoutubeService(
        apiKey: 'k',
        client: _api({
          'channelSections': (_) => _json({
            'items': [
              {
                'contentDetails': {
                  'playlists': ['p1'],
                },
              },
            ],
          }),
          'playlists': (_) => _json({'items': []}),
          'playlistItems': (_) => _json(_quotaError, 403),
        }),
      );

      await expectLater(
        service.fetchCatalog(),
        throwsA(isA<YoutubeApiException>()),
      );
    });

    test('playlist removida (404) é pulada sem derrubar as outras', () async {
      final service = YoutubeService(
        apiKey: 'k',
        client: _api({
          'channelSections': (_) => _json({
            'items': [
              for (final id in ['ok', 'removida'])
                {
                  'contentDetails': {
                    'playlists': [id],
                  },
                },
            ],
          }),
          'playlists': (_) => _json({'items': []}),
          'playlistItems': (uri) => uri.queryParameters['playlistId'] == 'ok'
              ? _json({
                  'items': [_item('v', '2026-01-01T00:00:00Z')],
                })
              : _json({
                  'error': {
                    'code': 404,
                    'errors': [
                      {'reason': 'playlistNotFound'},
                    ],
                  },
                }, 404),
        }),
      );

      final catalog = await service.fetchCatalog();
      expect(catalog.map((p) => p.id), ['ok']);
    });
  });

  group('UniteveRepository', () {
    final now = DateTime(2026, 11, 30, 12);

    test('salvo com menos de 6 h: não chama o YouTube', () async {
      final youtube = _FakeYoutube(() async => [_playlist]);
      final repo = UniteveRepository(
        youtube: youtube,
        cache: _FakeCache(
          UniteveCatalog(
            playlists: [_playlist],
            updatedAt: now.subtract(const Duration(hours: 5)),
          ),
        ),
        now: () => now,
      );

      final catalog = await repo.load();

      expect(youtube.calls, 0);
      expect(catalog.playlists, hasLength(1));
    });

    test('salvo com mais de 6 h: busca e salva', () async {
      final cache = _FakeCache(
        UniteveCatalog(
          playlists: [_playlist],
          updatedAt: now.subtract(const Duration(hours: 7)),
        ),
      );
      final youtube = _FakeYoutube(() async => [_playlist, _playlist]);
      final repo = UniteveRepository(
        youtube: youtube,
        cache: cache,
        now: () => now,
      );

      final catalog = await repo.load();

      expect(youtube.calls, 1);
      expect(cache.saves, 1);
      expect(catalog.playlists, hasLength(2));
      expect(catalog.failed, isFalse);
      expect(catalog.updatedAt, now);
    });

    test('force busca mesmo com o salvo válido', () async {
      final youtube = _FakeYoutube(() async => [_playlist]);
      final repo = UniteveRepository(
        youtube: youtube,
        cache: _FakeCache(
          UniteveCatalog(playlists: [_playlist], updatedAt: now),
        ),
        now: () => now,
      );

      await repo.load(force: true);

      expect(youtube.calls, 1);
    });

    test('erro com algo salvo: devolve o salvo com failed', () async {
      final saved = UniteveCatalog(
        playlists: [_playlist],
        updatedAt: now.subtract(const Duration(days: 2)),
      );
      final repo = UniteveRepository(
        youtube: _FakeYoutube(
          () async => throw const YoutubeApiException(403, 'quotaExceeded'),
        ),
        cache: _FakeCache(saved),
        now: () => now,
      );

      final catalog = await repo.load();

      expect(catalog.failed, isTrue);
      expect(catalog.playlists, hasLength(1));
      expect(catalog.updatedAt, saved.updatedAt);
    });

    test('erro sem nada salvo: lança', () async {
      final repo = UniteveRepository(
        youtube: _FakeYoutube(
          () async => throw const YoutubeApiException(403, 'quotaExceeded'),
        ),
        cache: _FakeCache(),
        now: () => now,
      );

      await expectLater(repo.load(), throwsA(isA<YoutubeApiException>()));
    });

    test('duas chamadas ao mesmo tempo fazem uma busca só', () async {
      final completer = Completer<List<UnitevePlaylist>>();
      final youtube = _FakeYoutube(() => completer.future);
      final repo = UniteveRepository(
        youtube: youtube,
        cache: _FakeCache(),
        now: () => now,
      );

      final a = repo.load();
      final b = UniteveRepository(
        youtube: youtube,
        cache: _FakeCache(),
        now: () => now,
      ).load();
      completer.complete([_playlist]);
      await Future.wait([a, b]);

      expect(youtube.calls, 1);
    });
  });

  group('cache (mapas)', () {
    test('playlist vai e volta pelo mapa salvo', () {
      final back = UnitevePlaylist.fromMap(_playlist.toMap())!;
      expect(back.id, 'p1');
      expect(back.videos.single.videoId, 'v1');
      expect(back.videos.single.publishedAt, DateTime(2026, 11, 1));
    });

    test('dado salvo incompleto é ignorado', () {
      expect(UnitevePlaylist.fromMap({'title': 'sem id'}), isNull);
      expect(UniteveVideo.fromMap({'videoId': 'v'}), isNull);
    });
  });
}
