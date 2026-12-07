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
