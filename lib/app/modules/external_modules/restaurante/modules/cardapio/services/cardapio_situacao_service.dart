import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';

import '../data/models/campus_model.dart';
import '../utils/ru_situacao.dart';

/// Situação aberto/fechado dos RUs.
///
/// O padrão é o horário (`Campus.isActive`). Por cima dele, uma nutricionista
/// pode abrir ou fechar um RU até uma data (ex.: feriado, manutenção). Essas
/// exceções ficam no parâmetro `ru_situacao` do **Remote Config do projeto
/// cardapioru**: leitura grátis e ilimitada, e as mudanças chegam em tempo
/// real aos apps abertos (`onConfigUpdated`). A escrita passa pela Cloud
/// Function `definirSituacaoRu`, que só aceita nutricionistas.
class CardapioSituacaoService extends GetxService {
  /// [conectar] = `false` só em testes (não acessa o Firebase).
  CardapioSituacaoService({this.conectar = true});

  final bool conectar;

  static const String parametro = 'ru_situacao';
  static const Duration _limite = Duration(seconds: 20);

  FirebaseRemoteConfig get _config =>
      FirebaseRemoteConfig.instanceFor(app: Firebase.app('cardapio'));

  FirebaseFunctions get _functions => FirebaseFunctions.instanceFor(
        app: Firebase.app('cardapio'),
        region: 'us-central1',
      );

  /// Exceções ativas por sigla do RU.
  final Rx<Map<String, ExcecaoRu>> excecoes = Rx<Map<String, ExcecaoRu>>({});

  StreamSubscription<RemoteConfigUpdate>? _tempoReal;

  @override
  void onInit() {
    super.onInit();
    if (conectar) unawaited(_iniciar());
  }

  @override
  void onClose() {
    _tempoReal?.cancel();
    super.onClose();
  }

  Future<void> _iniciar() async {
    try {
      await _config.setDefaults(const {parametro: '{}'});
      await _config.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 20),
        minimumFetchInterval: const Duration(minutes: 15),
      ));
      // O último valor recebido fica no aparelho: vale até chegar o novo.
      _aplicar();
      await _config.fetchAndActivate();
      _aplicar();
    } catch (e, s) {
      // Sem internet não vira issue (filtro do CrashReporter).
      CrashReporter.recordError(e, s, reason: 'carregar situação dos RUs');
    }
    try {
      _tempoReal = _config.onConfigUpdated.listen(
        (atualizacao) async {
          if (!atualizacao.updatedKeys.contains(parametro)) return;
          await _config.activate();
          _aplicar();
        },
        onError: (Object e, StackTrace s) => CrashReporter.recordError(e, s,
            reason: 'ouvir situação dos RUs em tempo real'),
      );
    } catch (e, s) {
      CrashReporter.recordError(e, s,
          reason: 'ouvir situação dos RUs em tempo real');
    }
  }

  void _aplicar() {
    excecoes.value = RuSituacaoRegras.lerJson(_config.getString(parametro));
  }

  /// Situação que a tela mostra para o RU [sigla].
  SituacaoRu situacao(String sigla) => RuSituacaoRegras.efetiva(
        sigla: sigla,
        agora: DateTime.now(),
        excecoes: excecoes.value,
        pelHorario: Campus.isActive(sigla),
      );

  /// Define a situação de um ou mais RUs de uma vez (só nutricionistas; a
  /// função confere). [situacao]: `aberto`, `fechado` ou `automatico`
  /// (volta ao horário). Lança em caso de erro ou tempo esgotado; quem chama
  /// mostra o aviso.
  Future<void> definir({
    required List<String> siglas,
    required String situacao,
    String? motivo,
    DateTime? ate,
  }) async {
    await _functions.httpsCallable('definirSituacaoRu').call<Object?>({
      'siglas': siglas,
      'situacao': situacao,
      'motivo': ?motivo,
      if (ate != null) 'ate': ate.toUtc().toIso8601String(),
    }).timeout(_limite);

    // Mostra na hora para quem mudou (os outros recebem pelo tempo real).
    final novas = Map<String, ExcecaoRu>.from(excecoes.value);
    for (final sigla in siglas) {
      if (situacao == 'automatico' || ate == null) {
        novas.remove(sigla);
      } else {
        novas[sigla] =
            ExcecaoRu(aberto: situacao == 'aberto', ate: ate, motivo: motivo);
      }
    }
    excecoes.value = novas;
  }
}
