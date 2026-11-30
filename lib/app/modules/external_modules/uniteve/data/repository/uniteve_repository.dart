import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_playlist.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/provider/uniteve_cache_provider.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/services/youtube_services.dart';

/// Playlists da UniTV com cache no aparelho, usadas pela tela da UniTV e
/// pelas Notícias da Home.
///
/// A YouTube Data API tem cota diária por chave; sem cache, cada abertura da
/// Home de cada usuário gastava cota e ela acabava (HTTP 403
/// `quotaExceeded`). Agora o YouTube só é consultado quando o salvo tem mais
/// de [maxAge]; em erro, vale o que está salvo.
class UniteveRepository {
  UniteveRepository({
    YoutubeService? youtube,
    UniteveCacheProvider? cache,
    DateTime Function()? now,
  }) : _youtube = youtube ?? YoutubeService.instance,
       _cache = cache ?? UniteveCacheProvider(),
       _now = now ?? DateTime.now;

  static const Duration maxAge = Duration(hours: 6);

  final YoutubeService _youtube;
  final UniteveCacheProvider _cache;
  final DateTime Function() _now;

  /// Busca em andamento, compartilhada entre a Home e a tela da UniTV.
  static Future<UniteveCatalog>? _inFlight;

  /// O que está salvo no aparelho, sem chamar o YouTube.
  Future<UniteveCatalog> readCached() async {
    try {
      return await _cache.read();
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'ler vídeos salvos da unitv');
      return const UniteveCatalog();
    }
  }

  /// O salvo ainda vale (tem conteúdo e menos de [maxAge]).
  bool isFresh(UniteveCatalog catalog) {
    final updatedAt = catalog.updatedAt;
    return !catalog.isEmpty &&
        updatedAt != null &&
        _now().difference(updatedAt) < maxAge;
  }

  /// Playlists para mostrar. Usa o salvo enquanto valer; senão (ou com
  /// [force]) busca no YouTube e salva. Se a busca falhar, devolve o salvo
  /// com `failed = true`; sem nada salvo, lança o erro.
  Future<UniteveCatalog> load({bool force = false}) {
    return _inFlight ??= _load(force).whenComplete(() => _inFlight = null);
  }

  Future<UniteveCatalog> _load(bool force) async {
    final cached = await readCached();
    if (!force && isFresh(cached)) return cached;

    try {
      final playlists = await _youtube.fetchCatalog();
      final now = _now();
      try {
        await _cache.save(playlists, now);
      } catch (e, s) {
        CrashReporter.recordError(e, s, reason: 'salvar vídeos da unitv');
      }
      return UniteveCatalog(playlists: playlists, updatedAt: now);
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'carregar vídeos da unitv');
      debugPrint('Erro ao buscar vídeos da UniTV: $e');
      if (cached.isEmpty) rethrow;
      return UniteveCatalog(
        playlists: cached.playlists,
        updatedAt: cached.updatedAt,
        failed: true,
      );
    }
  }
}
