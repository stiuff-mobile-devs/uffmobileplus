import 'package:hive_flutter/hive_flutter.dart';
import 'package:uffmobileplus/app/modules/external_modules/uniteve/data/models/uniteve_playlist.dart';

/// Playlists da UniTV guardadas no aparelho (Hive) com a data da última busca
/// no YouTube. O conteúdo é público, então não separa por usuário.
class UniteveCacheProvider {
  static const String _boxName = 'uniteve';
  static const String _key = 'catalogo';

  Future<Box> _box() async => Hive.isBoxOpen(_boxName)
      ? Hive.box(_boxName)
      : await Hive.openBox(_boxName);

  /// O que está salvo (vazio, com `updatedAt` null, se nunca salvou).
  Future<UniteveCatalog> read() async {
    final raw = (await _box()).get(_key);
    if (raw is! Map) return const UniteveCatalog();
    final list = raw['playlists'];
    return UniteveCatalog(
      playlists: list is List
          ? list
                .whereType<Map>()
                .map(UnitevePlaylist.fromMap)
                .whereType<UnitevePlaylist>()
                .toList()
          : const [],
      updatedAt: DateTime.tryParse(raw['atualizadoEm']?.toString() ?? ''),
    );
  }

  Future<void> save(List<UnitevePlaylist> playlists, DateTime updatedAt) async {
    await (await _box()).put(_key, {
      'playlists': [for (final p in playlists) p.toMap()],
      'atualizadoEm': updatedAt.toIso8601String(),
    });
  }
}
