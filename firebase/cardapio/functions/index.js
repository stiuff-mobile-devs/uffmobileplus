/**
 * Cloud Functions do cardápio (projeto cardapioru-ddc0d).
 *
 * syncCardapioClaims: confere se quem chamou está no grupo Google das
 * nutricionistas e grava o custom claim `cardapio_admin` (true/false) no
 * usuário do Firebase Auth do cardapioru. As regras do Firestore só deixam
 * escrever quem tem `cardapio_admin == true`.
 *
 * Fluxo:
 * 1. O app chama a função logado no Firebase do cardapio (login Google) e
 *    envia o ID token do app uffmobileplus (projeto uff-mobile-plus), que é o
 *    token aceito pela API de grupos da UFF.
 * 2. A função valida esse token (assinatura do Google, projeto
 *    uff-mobile-plus) e confere que o e-mail é o mesmo de quem chamou.
 * 3. Consulta a API de grupos e grava o claim.
 *
 * Se a API de grupos falhar, o claim atual NÃO muda (uma falha passageira não
 * tira nem dá permissão).
 */
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineString } = require('firebase-functions/params');
const logger = require('firebase-functions/logger');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getRemoteConfig } = require('firebase-admin/remote-config');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

// Valores no arquivo functions/.env (fora do git). Ver .env.example.
const GRUPOS_HOST = defineString('GDI_GROUPS_HOST');
const GRUPOS_PATH = defineString('GDI_GROUP_MEMBERS_PATH');
const UFFMOBILE_PROJECT_ID = defineString('UFFMOBILEPLUS_PROJECT_ID', {
  default: 'uff-mobile-plus',
});

const GRUPO_NUTRICIONISTAS = 'administradores-cardapio.proaes@id.uff.br';
const CLAIM = 'cardapio_admin';

// App padrão: o próprio cardapioru (onde o claim é gravado).
initializeApp();

// Segundo app, só para validar tokens do uff-mobile-plus. Validar um ID token
// usa as chaves públicas do Google: não precisa de credencial daquele projeto.
let uffMobileApp;
function authUffMobile() {
  if (!uffMobileApp) {
    uffMobileApp = initializeApp(
      { projectId: UFFMOBILE_PROJECT_ID.value() },
      'uffmobileplus',
    );
  }
  return getAuth(uffMobileApp);
}

const normalizar = (email) => (email || '').trim().toLowerCase();

async function membrosDoGrupo(idToken) {
  const url = new URL(`https://${GRUPOS_HOST.value()}`);
  url.pathname = GRUPOS_PATH.value();
  url.searchParams.set('email', GRUPO_NUTRICIONISTAS);

  const resposta = await fetch(url, {
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${idToken}`,
    },
    signal: AbortSignal.timeout(15000),
  });
  if (!resposta.ok) {
    throw new Error(`API de grupos respondeu ${resposta.status}`);
  }
  const corpo = await resposta.json();
  return Array.isArray(corpo.members) ? corpo.members : [];
}

exports.syncCardapioClaims = onCall(
  { region: 'us-central1', maxInstances: 5 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Faça login com o Google.');
    }
    const emailChamador = normalizar(request.auth.token.email);
    if (!emailChamador || request.auth.token.email_verified !== true) {
      throw new HttpsError('permission-denied', 'E-mail não verificado.');
    }

    const idToken = request.data && request.data.idToken;
    if (typeof idToken !== 'string' || idToken.length === 0) {
      throw new HttpsError('invalid-argument', 'Token ausente.');
    }

    let tokenUff;
    try {
      tokenUff = await authUffMobile().verifyIdToken(idToken);
    } catch (e) {
      throw new HttpsError('unauthenticated', 'Token inválido.');
    }
    if (normalizar(tokenUff.email) !== emailChamador) {
      throw new HttpsError('permission-denied', 'Contas diferentes.');
    }

    let membros;
    try {
      membros = await membrosDoGrupo(idToken);
    } catch (e) {
      // Sem e-mails nem tokens no log: só o motivo.
      logger.error('Falha ao consultar a API de grupos', { motivo: String(e.message || e) });
      throw new HttpsError('unavailable', 'Grupos indisponíveis.');
    }
    const ehNutricionista = membros.some(
      (m) => normalizar(m && m.email) === emailChamador,
    );

    // Mantém outros claims que o usuário já tenha.
    const auth = getAuth();
    const usuario = await auth.getUser(request.auth.uid);
    const atuais = usuario.customClaims || {};
    if (atuais[CLAIM] !== ehNutricionista) {
      await auth.setCustomUserClaims(request.auth.uid, {
        ...atuais,
        [CLAIM]: ehNutricionista,
      });
    }

    return { [CLAIM]: ehNutricionista };
  },
);

/**
 * definirSituacaoRu: uma nutricionista abre ou fecha um RU fora do horário.
 *
 * Grava no parâmetro `ru_situacao` (JSON) do Remote Config deste projeto
 * (cardapioru). O app lê esse parâmetro de graça e recebe a mudança em tempo
 * real. Cada exceção tem validade (`ate`): vencida, o RU volta ao horário.
 *
 * Entrada: { siglas: ['gr', ...], situacao: 'aberto' | 'fechado' | 'automatico',
 *            motivo?, ate? }   (aceita também `sigla` com um RU só)
 * - 'automatico' remove a exceção do RU.
 * - 'fechado' exige motivo. `ate` no futuro e no máximo 30 dias à frente.
 */
const PARAM_SITUACAO = 'ru_situacao';
const SIGLAS = ['gr', 'pv', 're', 've', 'hu'];
const MAX_DIAS = 30;

function lerSituacoes(template) {
  const valor = template.parameters[PARAM_SITUACAO]?.defaultValue?.value;
  if (!valor) return {};
  try {
    const dados = JSON.parse(valor);
    return dados && typeof dados === 'object' && !Array.isArray(dados) ? dados : {};
  } catch (e) {
    return {};
  }
}

exports.definirSituacaoRu = onCall(
  { region: 'us-central1', maxInstances: 2 },
  async (request) => {
    if (request.auth?.token?.cardapio_admin !== true) {
      throw new HttpsError('permission-denied', 'Só nutricionistas.');
    }

    const dados = request.data || {};
    const { situacao } = dados;
    const siglas = Array.isArray(dados.siglas)
      ? [...new Set(dados.siglas)]
      : (dados.sigla ? [dados.sigla] : []);
    if (siglas.length === 0 || !siglas.every((s) => SIGLAS.includes(s))) {
      throw new HttpsError('invalid-argument', 'Restaurante inválido.');
    }
    if (!['aberto', 'fechado', 'automatico'].includes(situacao)) {
      throw new HttpsError('invalid-argument', 'Situação inválida.');
    }

    let entrada = null;
    if (situacao !== 'automatico') {
      const motivo = typeof request.data.motivo === 'string'
        ? request.data.motivo.trim().slice(0, 120)
        : '';
      if (situacao === 'fechado' && !motivo) {
        throw new HttpsError('invalid-argument', 'Informe o motivo.');
      }
      const ate = new Date(request.data.ate);
      const agora = Date.now();
      if (Number.isNaN(ate.getTime()) || ate.getTime() <= agora ||
          ate.getTime() > agora + MAX_DIAS * 24 * 60 * 60 * 1000) {
        throw new HttpsError('invalid-argument', 'Validade inválida.');
      }
      // Sem e-mail aqui: o Remote Config é baixado por todos os aparelhos.
      entrada = {
        situacao,
        ate: ate.toISOString(),
        ...(motivo ? { motivo } : {}),
      };
    }

    const rc = getRemoteConfig();
    // Nova tentativa se outra pessoa publicou no meio (ETag mudou).
    for (let tentativa = 1; tentativa <= 3; tentativa++) {
      const template = await rc.getTemplate();
      const situacoes = lerSituacoes(template);

      // Limpa exceções vencidas e aplica a nova.
      const agora = Date.now();
      for (const [s, e] of Object.entries(situacoes)) {
        if (!e || !e.ate || new Date(e.ate).getTime() <= agora) delete situacoes[s];
      }
      for (const sigla of siglas) {
        if (entrada) {
          situacoes[sigla] = entrada;
        } else {
          delete situacoes[sigla];
        }
      }

      template.parameters[PARAM_SITUACAO] = {
        defaultValue: { value: JSON.stringify(situacoes) },
        valueType: 'JSON',
        description: 'Exceções de aberto/fechado dos RUs (app UFF Mobile Plus). ' +
          'Gravado pela função definirSituacaoRu: não editar à mão.',
      };

      try {
        await rc.validateTemplate(template);
        await rc.publishTemplate(template);
        // Auditoria (quem mudou): coleção que só a função grava e só o
        // console lê (as regras bloqueiam coleções não listadas).
        // A situação já foi publicada: falha aqui não vira erro para o app.
        try {
          await getFirestore().collection('situacao_ru_historico').add({
            siglas,
            situacao,
            motivo: entrada?.motivo ?? null,
            ate: entrada?.ate ?? null,
            por: normalizar(request.auth.token.email),
            em: FieldValue.serverTimestamp(),
          });
        } catch (e) {
          logger.error('Falha ao gravar o histórico da situação do RU', {
            siglas, motivo: String(e.code || e.message || e),
          });
        }
        // Sem e-mail no log: só o que mudou.
        logger.info('Situação do RU alterada', { siglas, situacao });
        return { ok: true };
      } catch (e) {
        const conflito = String(e.code || e.message || '').includes('etag') ||
          String(e.code || '').includes('failed-precondition');
        if (!conflito || tentativa === 3) {
          logger.error('Falha ao publicar a situação do RU', {
            siglas, motivo: String(e.code || e.message || e),
          });
          throw new HttpsError('internal', 'Não foi possível salvar.');
        }
      }
    }
    throw new HttpsError('internal', 'Não foi possível salvar.');
  },
);
