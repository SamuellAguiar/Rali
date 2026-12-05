// Testes das regras do Firestore no emulador. Rodar dentro de code/:
//   npm --prefix tools/firestore_rules_test install
//   firebase emulators:exec --config tools/firestore_rules_test/firebase.json --only firestore --project demo-rali "node --test tools/firestore_rules_test/rules.test.js"
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  getDocs,
  collection,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
  deleteDoc,
} from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-rali',
    firestore: {
      rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});

after(async () => {
  await env.cleanup();
});

// Dois espaços publicados, cada um com o seu dono: `rali` (dono) e `outra` (dono2);
// e `rascunho`, ainda não publicado (dono3).
const V = 'venues/rali';
const W = 'venues/outra';

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const venue = (name, ownerUid, published) => ({ name, address: '', ownerUid, createdAt: new Date(), published });
    await setDoc(doc(db, V), venue('Rali', 'dono', true));
    await setDoc(doc(db, W), venue('Outra Arena', 'dono2', true));
    await setDoc(doc(db, 'venues/rascunho'), venue('Rascunho', 'dono3', false));
    await setDoc(doc(db, 'admins/dono'), { venueId: 'rali' });
    await setDoc(doc(db, 'admins/dono2'), { venueId: 'outra' });
    await setDoc(doc(db, 'admins/dono3'), { venueId: 'rascunho' });
    await setDoc(doc(db, `${V}/courts/ouro`), { name: 'Ouro', surface: 'saibro', active: true, order: 0 });
    await setDoc(doc(db, `${V}/courts/inativa`), { name: 'Inativa', surface: 'grama', active: false, order: 1 });
    await setDoc(doc(db, `${W}/courts/ouro`), { name: 'Ouro', surface: 'saibro', active: true, order: 0 });
  });
});

const anon = () => env.unauthenticatedContext().firestore();
const owner = () => env.authenticatedContext('dono').firestore();
const otherOwner = () => env.authenticatedContext('dono2').firestore();
const stranger = () => env.authenticatedContext('intruso').firestore();

// Amanhã (UTC): sempre dentro da janela de reserva das regras.
const plusDays = (n) => new Date(Date.now() + n * 86400000).toISOString().slice(0, 10);
const DATE = plusDays(1);
const compact = (date) => date.replaceAll('-', '');
const hh = (h) => String(h).padStart(2, '0');
const slotId = (courtId, date, hour) => `${courtId}_${compact(date)}_${hh(hour)}`;
const sha = (code) => createHash('sha256').update(code).digest('hex');
const CODE = (c) => `TN-${c.repeat(4)}-${c.repeat(4)}-${c.repeat(4)}-${c.repeat(4)}`;
const A = CODE('A');
const B = CODE('B');
const C = CODE('C');
const ticketId = (phone, date, n) => `${phone}_${compact(date)}_${n}`;

/** Mesma lógica do app (FirestoreBookingRepository.createBooking), em JS. */
async function createBooking(db, { code, venue = 'rali', courtId = 'ouro', date = DATE, hour = 16, phone = '31988123401', name = 'Maria Souza' }) {
  const id = slotId(courtId, date, hour);
  const base = `venues/${venue}`;
  const hash = sha(code);
  return runTransaction(db, async (tx) => {
    const venueSnap = await tx.get(doc(db, base));
    const court = await tx.get(doc(db, `${base}/courts`, courtId));
    const slot = await tx.get(doc(db, `${base}/slots`, id));
    const block = await tx.get(doc(db, `${base}/blocks`, id));
    // O app também lê a reserva (que ainda não existe) para detectar colisão de código.
    await tx.get(doc(db, 'bookings', code));
    const tickets = [];
    for (const n of [1, 2]) tickets.push(await tx.get(doc(db, `${base}/clientDays`, ticketId(phone, date, n))));

    if (!court.exists() || !court.data().active) throw new Error('quadra indisponível');
    if (slot.exists() || block.exists()) throw new Error('horário indisponível');
    const free = tickets.findIndex((t) => !t.exists());
    if (free < 0) throw new Error('limite diário');
    const tId = ticketId(phone, date, free + 1);

    tx.set(doc(db, `${base}/slots`, id), { courtId, date, hour, bookingHash: hash });
    tx.set(doc(db, 'bookings', code), {
      venueId: venue, venueName: venueSnap.data().name,
      courtId, date, hour,
      courtName: court.data().name, surface: court.data().surface,
      clientName: name, clientPhone: phone,
      status: 'active', createdAt: serverTimestamp(),
    });
    tx.set(doc(db, `${base}/clientDays`, tId), { phone, date, n: free + 1, bookingHash: hash });
    tx.set(doc(db, `${base}/proofs`, hash), { token: code, courtId, date, hour, phone, ticketId: tId });
  });
}

/** Mesma lógica do app (FirestoreBookingRepository.cancelBooking). */
async function cancelBooking(db, code, venue = 'rali') {
  const base = `venues/${venue}`;
  const hash = sha(code);
  return runTransaction(db, async (tx) => {
    const booking = await tx.get(doc(db, 'bookings', code));
    const b = booking.data();
    let found = null;
    for (const n of [1, 2]) {
      const id = ticketId(b.clientPhone, b.date, n);
      const t = await tx.get(doc(db, `${base}/clientDays`, id));
      if (t.exists() && t.data().bookingHash === hash) found = id;
    }
    tx.update(doc(db, 'bookings', code), { status: 'cancelled', cancelledAt: serverTimestamp() });
    tx.delete(doc(db, `${base}/slots`, slotId(b.courtId, b.date, b.hour)));
    tx.delete(doc(db, `${base}/clientDays`, found));
    tx.delete(doc(db, `${base}/proofs`, hash));
  });
}

/**
 * Escreve os documentos de uma reserva sem as verificações do app, para testar
 * só as regras. As opções trocam ou omitem partes.
 */
function createBookingRaw(db, {
  code, venue = 'rali', bookingVenue = venue, venueName, courtId = 'ouro', date = DATE, hour = 16,
  phone = '31988123401', name = 'Maria Souza', courtName, surface, createdAt,
  omit = [], slotExtra = {}, proofExtra = {}, ticketN = 1,
}) {
  const batch = writeBatch(db);
  const names = { rali: 'Rali', outra: 'Outra Arena' };
  const hash = sha(code);
  const tId = ticketId(phone, date, ticketN);
  if (!omit.includes('slot')) {
    batch.set(doc(db, `venues/${venue}/slots`, slotId(courtId, date, hour)), { courtId, date, hour, bookingHash: hash, ...slotExtra });
  }
  if (!omit.includes('booking')) {
    batch.set(doc(db, 'bookings', code), {
      venueId: bookingVenue, venueName: venueName ?? names[bookingVenue] ?? 'Fantasma',
      courtId, date, hour, courtName: courtName ?? 'Ouro', surface: surface ?? 'saibro',
      clientName: name, clientPhone: phone, status: 'active', createdAt: createdAt ?? serverTimestamp(),
    });
  }
  if (!omit.includes('ticket')) {
    batch.set(doc(db, `venues/${venue}/clientDays`, tId), { phone, date, n: ticketN, bookingHash: hash });
  }
  if (!omit.includes('proof')) {
    batch.set(doc(db, `venues/${venue}/proofs`, hash), { token: code, courtId, date, hour, phone, ticketId: tId, ...proofExtra });
  }
  return batch.commit();
}

describe('quadras', () => {
  const nova = { name: 'Nova', surface: 'saibro', active: true, order: 2 };

  it('qualquer pessoa lê, só o proprietário do espaço escreve', async () => {
    await assertSucceeds(getDoc(doc(anon(), `${V}/courts/ouro`)));
    await assertFails(setDoc(doc(anon(), `${V}/courts/nova`), nova));
    await assertSucceeds(setDoc(doc(owner(), `${V}/courts/nova`), nova));
  });

  it('ter conta no Firebase Auth não basta para ser proprietário', async () => {
    await assertFails(setDoc(doc(stranger(), `${V}/courts/nova`), nova));
  });

  it('o proprietário de um espaço não mexe nas quadras de outro', async () => {
    await assertFails(setDoc(doc(otherOwner(), `${V}/courts/nova`), nova));
    await assertFails(updateDoc(doc(otherOwner(), `${V}/courts/ouro`), { active: false }));
    await assertSucceeds(setDoc(doc(otherOwner(), `${W}/courts/nova`), nova));
  });

  it('a quadra tem campos e valores válidos', async () => {
    await assertFails(setDoc(doc(owner(), `${V}/courts/x`), { ...nova, surface: 'lava' }));
    await assertFails(setDoc(doc(owner(), `${V}/courts/x`), { ...nova, extra: 1 }));
    await assertFails(setDoc(doc(owner(), `${V}/courts/x`), { ...nova, name: 'N'.repeat(31) }));
    await assertFails(setDoc(doc(owner(), `${V}/courts/x`), { ...nova, active: 'sim' }));
    await assertSucceeds(updateDoc(doc(owner(), `${V}/courts/ouro`), { name: 'Ouro Velho', surface: 'rapido' }));
  });
});

describe('espaços e proprietários', () => {
  const venueData = (uid, over = {}) => ({ name: 'Arena Nova', address: 'Rua A, 10', ownerUid: uid, createdAt: new Date(), published: false, ...over });

  /** Cadastro do app: espaço (não publicado) e admins/{uid} na mesma operação. */
  function register(db, uid, venueId, over = {}) {
    const batch = writeBatch(db);
    batch.set(doc(db, `venues/${venueId}`), venueData(uid, over));
    batch.set(doc(db, `admins/${uid}`), { venueId });
    return batch.commit();
  }

  it('qualquer pessoa vê a lista de espaços publicados, e só eles', async () => {
    const snap = await assertSucceeds(getDocs(query(collection(anon(), 'venues'), where('published', '==', true))));
    if (snap.size !== 2) throw new Error(`esperava 2 espaços, vieram ${snap.size}`);
    // Sem o filtro, a consulta poderia trazer o rascunho: recusada.
    await assertFails(getDocs(collection(anon(), 'venues')));
  });

  it('um espaço não publicado só é visto pelo dono', async () => {
    await assertFails(getDoc(doc(anon(), 'venues/rascunho')));
    await assertFails(getDoc(doc(otherOwner(), 'venues/rascunho')));
    await assertSucceeds(getDoc(doc(env.authenticatedContext('dono3').firestore(), 'venues/rascunho')));
  });

  it('um novo proprietário cria a conta e o próprio espaço, ainda não publicado', async () => {
    await assertSucceeds(register(env.authenticatedContext('novo').firestore(), 'novo', 'arena-nova'));
    await assertSucceeds(setDoc(doc(env.authenticatedContext('novo').firestore(), 'venues/arena-nova/courts/q1'), { name: 'Q1', surface: 'rapido', active: true, order: 0 }));
  });

  it('o cadastro do app (transação que lê o espaço antes de criá-lo) funciona', async () => {
    // FirebaseAuthRepository._createVenue: lê `venues/<id>` para achar um id livre
    // e cria o espaço e o admins/{uid} na mesma transação.
    const db = env.authenticatedContext('novo').firestore();
    await assertSucceeds(runTransaction(db, async (tx) => {
      const venueRef = doc(db, 'venues/arena-nova');
      const existing = await tx.get(venueRef);
      if (existing.exists()) throw new Error('id ocupado');
      tx.set(venueRef, venueData('novo'));
      tx.set(doc(db, 'admins/novo'), { venueId: 'arena-nova' });
    }));
  });

  it('ler um espaço que não existe não é negado (devolve vazio)', async () => {
    const snap = await assertSucceeds(getDoc(doc(env.authenticatedContext('novo').firestore(), 'venues/nao-existe')));
    if (snap.exists()) throw new Error('não deveria existir');
    await assertSucceeds(getDoc(doc(anon(), 'venues/nao-existe')));
  });

  it('o espaço nasce não publicado', async () => {
    await assertFails(register(env.authenticatedContext('novo').firestore(), 'novo', 'arena-nova', { published: true }));
  });

  it('publicar exige e-mail confirmado', async () => {
    const unverified = env.authenticatedContext('dono3').firestore();
    const verified = env.authenticatedContext('dono3', { email_verified: true }).firestore();
    await assertFails(updateDoc(doc(unverified, 'venues/rascunho'), { published: true }));
    await assertSucceeds(updateDoc(doc(verified, 'venues/rascunho'), { published: true }));
    // Já publicado, editar o nome não exige a confirmação de novo.
    await assertSucceeds(updateDoc(doc(env.authenticatedContext('dono3').firestore(), 'venues/rascunho'), { name: 'Arena Rascunho' }));
    // E despublicar é sempre permitido.
    await assertSucceeds(updateDoc(doc(env.authenticatedContext('dono3').firestore(), 'venues/rascunho'), { published: false }));
  });

  it('um espaço antigo, sem o campo published, continua editável e se publica com e-mail confirmado', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'venues/antigo'), { name: 'Arena Antiga', address: '', ownerUid: 'dono4', createdAt: new Date() });
      await setDoc(doc(ctx.firestore(), 'admins/dono4'), { venueId: 'antigo' });
    });
    // Sem o campo, o espaço não aparece na lista dos clientes.
    const snap = await getDocs(query(collection(anon(), 'venues'), where('published', '==', true)));
    if (snap.docs.some((d) => d.id === 'antigo')) throw new Error('o espaço antigo não deveria estar na lista');
    await assertFails(getDoc(doc(anon(), 'venues/antigo')));
    await assertSucceeds(updateDoc(doc(env.authenticatedContext('dono4').firestore(), 'venues/antigo'), { name: 'Arena Antiga Nova' }));
    await assertFails(updateDoc(doc(env.authenticatedContext('dono4').firestore(), 'venues/antigo'), { published: true }));
    await assertSucceeds(updateDoc(doc(env.authenticatedContext('dono4', { email_verified: true }).firestore(), 'venues/antigo'), { published: true }));
  });

  it('exige login, e o dono do espaço é quem cria', async () => {
    await assertFails(register(anon(), 'novo', 'arena-nova'));
    await assertFails(register(env.authenticatedContext('novo').firestore(), 'novo', 'arena-nova', { ownerUid: 'outro' }));
  });

  it('não dá para criar o espaço sem o admins/{uid} correspondente', async () => {
    await assertFails(setDoc(doc(env.authenticatedContext('novo').firestore(), 'venues/arena-nova'), venueData('novo')));
  });

  it('cada proprietário tem um único espaço', async () => {
    await assertFails(register(owner(), 'dono', 'segunda-arena'));
  });

  it('não sobrescreve nem rouba o espaço de outro', async () => {
    await assertFails(register(env.authenticatedContext('novo').firestore(), 'novo', 'rali'));
    await assertFails(setDoc(doc(env.authenticatedContext('novo').firestore(), 'admins/novo'), { venueId: 'rali' }));
    await assertFails(setDoc(doc(stranger(), 'admins/intruso'), { venueId: 'outra' }));
  });

  it('valida o nome, o id do espaço e os campos', async () => {
    const db = () => env.authenticatedContext('novo').firestore();
    await assertFails(register(db(), 'novo', 'arena-nova', { name: 'Ab' }));
    await assertFails(register(db(), 'novo', 'Arena Nova'));
    await assertFails(register(db(), 'novo', 'arena-nova', { extra: 'x' }));
  });

  it('o dono edita nome e endereço, mas não o dono do espaço', async () => {
    await assertSucceeds(updateDoc(doc(owner(), V), { name: 'Rali Arena', address: 'Rua B, 20' }));
    await assertFails(updateDoc(doc(owner(), V), { ownerUid: 'intruso' }));
    await assertFails(updateDoc(doc(otherOwner(), V), { name: 'Roubado' }));
    await assertFails(updateDoc(doc(anon(), V), { name: 'Roubado' }));
    await assertFails(deleteDoc(doc(owner(), V)));
  });

  it('o admins/{uid} só é lido pelo próprio dono e nunca muda', async () => {
    await assertSucceeds(getDoc(doc(owner(), 'admins/dono')));
    await assertFails(getDoc(doc(anon(), 'admins/dono')));
    await assertFails(getDoc(doc(otherOwner(), 'admins/dono')));
    await assertFails(updateDoc(doc(owner(), 'admins/dono'), { venueId: 'outra' }));
  });
});

describe('criar reserva', () => {
  it('o cliente anônimo reserva um horário livre', async () => {
    await assertSucceeds(createBooking(anon(), { code: A }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      assertDoc(await getDoc(doc(db, `${V}/slots/${slotId('ouro', DATE, 16)}`)));
      const booking = await getDoc(doc(db, `bookings/${A}`));
      assertDoc(booking);
      if (booking.data().venueId !== 'rali') throw new Error('a reserva deveria guardar o espaço');
      assertDoc(await getDoc(doc(db, `${V}/proofs/${sha(A)}`)));
    });
  });

  it('o mesmo horário em espaços diferentes não conflita', async () => {
    await assertSucceeds(createBooking(anon(), { code: A }));
    await assertSucceeds(createBooking(anon(), { code: B, venue: 'outra' }));
  });

  it('não existem duas reservas no mesmo horário', async () => {
    await assertSucceeds(createBooking(anon(), { code: A }));
    await assert_rejects(createBooking(anon(), { code: B, phone: '31999990000' }));
    // Mesmo contornando a verificação do app, as regras recusam sobrescrever a trava.
    await assertFails(createBookingRaw(anon(), { code: C, phone: '31999990000', name: 'Joao Pereira' }));
  });

  it('dois pedidos simultâneos pelo mesmo horário: só um vence', async () => {
    const results = await Promise.allSettled([
      createBooking(anon(), { code: A, phone: '31988123401' }),
      createBooking(anon(), { code: B, phone: '31999990000', name: 'Joao Pereira' }),
    ]);
    const ok = results.filter((r) => r.status === 'fulfilled').length;
    if (ok !== 1) throw new Error(`esperava 1 vencedor, houve ${ok}: ${JSON.stringify(results.map((r) => r.status))}`);
  });

  it('não existe reserva sem trava, nem trava sem reserva, nem sem a prova', async () => {
    await assertFails(createBookingRaw(anon(), { code: A, omit: ['slot'] }));
    await assertFails(createBookingRaw(anon(), { code: A, omit: ['booking'] }));
    await assertFails(createBookingRaw(anon(), { code: A, omit: ['proof'] }));
    // Trava sozinha, com o hash de um código qualquer: não há prova nem reserva.
    const db = anon();
    await assertFails(setDoc(doc(db, `${V}/slots/${slotId('ouro', DATE, 16)}`), { courtId: 'ouro', date: DATE, hour: 16, bookingHash: sha(A) }));
  });

  it('recusa quadra desativada, horário fora do expediente e bloqueado', async () => {
    await assert_rejects(createBooking(anon(), { code: A, courtId: 'inativa' }));
    await assertFails(createBookingRaw(anon(), { code: A, courtId: 'inativa' }));
    await assertFails(createBookingRaw(anon(), { code: A, hour: 22 }));
    await assertFails(createBookingRaw(anon(), { code: A, hour: 6 }));

    await assertSucceeds(setDoc(doc(owner(), `${V}/blocks/${slotId('ouro', DATE, 20)}`), { courtId: 'ouro', date: DATE, hour: 20 }));
    await assertFails(createBookingRaw(anon(), { code: A, hour: 20 }));
  });

  it('recusa código, telefone e nome inválidos', async () => {
    await assertFails(createBookingRaw(anon(), { code: 'XX-0000' }));
    await assertFails(createBookingRaw(anon(), { code: 'TN-AAAA' }));
    await assertFails(createBookingRaw(anon(), { code: A, phone: '123' }));
    await assertFails(createBookingRaw(anon(), { code: A, name: 'Ana' }));
  });

  it('a reserva cita o espaço certo, com o nome verdadeiro dele', async () => {
    await assertFails(createBookingRaw(anon(), { code: A, venueName: 'Nome Inventado' }));
    await assertFails(createBookingRaw(anon(), { code: A, bookingVenue: 'outra' }));
    await assertFails(createBookingRaw(anon(), { code: A, venue: 'fantasma', bookingVenue: 'fantasma' }));
  });

  it('a quadra e o piso da reserva são os da quadra de verdade', async () => {
    await assertFails(createBookingRaw(anon(), { code: A, courtName: 'Quadra VIP, pague no Pix' }));
    await assertFails(createBookingRaw(anon(), { code: A, courtName: 'O'.repeat(5000) }));
    await assertFails(createBookingRaw(anon(), { code: A, surface: 'qualquer coisa' }));
  });

  it('o horário de criação é o do servidor', async () => {
    await assertFails(createBookingRaw(anon(), { code: A, createdAt: new Date('2001-01-01') }));
  });

  it('só se reserva dentro da janela de dias do app', async () => {
    await assertFails(createBookingRaw(anon(), { code: A, date: '2026-99-99' }));
    await assertFails(createBookingRaw(anon(), { code: A, date: '2099-01-01' }));
    await assertFails(createBookingRaw(anon(), { code: A, date: plusDays(-5) }));
    await assertFails(createBookingRaw(anon(), { code: A, date: plusDays(30) }));
    await assertSucceeds(createBookingRaw(anon(), { code: A, date: plusDays(6) }));
  });

  it('a trava só aceita os campos esperados, sem o código nem texto extra', async () => {
    await assertFails(createBookingRaw(anon(), { code: A, slotExtra: { bookingCode: A } }));
    await assertFails(createBookingRaw(anon(), { code: A, slotExtra: { nota: 'x' } }));
  });

  it('o limite é de 2 reservas por cliente por dia', async () => {
    await assertSucceeds(createBooking(anon(), { code: A, hour: 15 }));
    await assertSucceeds(createBooking(anon(), { code: B, hour: 16 }));
    await assert_rejects(createBooking(anon(), { code: C, hour: 17 }));
    // Forçar um terceiro bilhete (n = 3) ou reaproveitar um ocupado também é recusado.
    await assertFails(createBookingRaw(anon(), { code: C, hour: 17, ticketN: 3 }));
    await assertFails(createBookingRaw(anon(), { code: C, hour: 17, ticketN: 1 }));
    await assertFails(createBookingRaw(anon(), { code: C, hour: 17, ticketN: 2 }));
  });

  it('não dá para reservar sem usar um bilhete do dia', async () => {
    await assertFails(createBookingRaw(anon(), { code: A, omit: ['ticket'] }));
  });

  it('o limite de 2 é por espaço', async () => {
    await assertSucceeds(createBooking(anon(), { code: A, hour: 15 }));
    await assertSucceeds(createBooking(anon(), { code: B, hour: 16 }));
    await assertSucceeds(createBooking(anon(), { code: C, venue: 'outra', hour: 17 }));
  });
});

describe('bilhetes do dia (limite de 2)', () => {
  const t1 = `${V}/clientDays/${ticketId('31988123401', DATE, 1)}`;

  it('ninguém cria bilhete para o telefone de outra pessoa sem uma reserva', async () => {
    await assertFails(setDoc(doc(anon(), t1), { phone: '31988123401', date: DATE, n: 1, bookingHash: sha(A) }));
    await assertFails(setDoc(doc(anon(), t1), { phone: '31988123401', date: DATE, n: 1, bookingHash: 'x'.repeat(64) }));
    await assertFails(setDoc(doc(anon(), t1), { phone: '31988123401', date: DATE, n: 1, bookingHash: sha(A), count: 2 }));
  });

  it('um bilhete não se altera nem se apaga fora do cancelamento', async () => {
    await createBooking(anon(), { code: A });
    await assertFails(updateDoc(doc(anon(), t1), { n: 2 }));
    await assertFails(updateDoc(doc(anon(), t1), { bookingHash: sha(B) }));
    await assertFails(deleteDoc(doc(anon(), t1)));
    await assertFails(deleteDoc(doc(owner(), t1)));
  });

  it('o bilhete só é legível sabendo o id, sem listagem', async () => {
    await createBooking(anon(), { code: A });
    await assertSucceeds(getDoc(doc(anon(), t1)));
    await assertFails(getDocs(collection(anon(), `${V}/clientDays`)));
  });

  it('o bilhete antigo, com contador, não existe mais', async () => {
    await assertFails(setDoc(doc(anon(), `${V}/clientDays/31988123401_${compact(DATE)}`), { phone: '31988123401', date: DATE, count: 1 }));
  });
});

describe('o código da reserva não aparece em documentos públicos', () => {
  beforeEach(async () => {
    await createBooking(anon(), { code: A });
  });

  it('o público lista os horários ocupados, sem código nem dado pessoal', async () => {
    const snap = await assertSucceeds(getDocs(collection(anon(), `${V}/slots`)));
    if (snap.size !== 1) throw new Error(`esperava 1 trava, vieram ${snap.size}`);
    const data = snap.docs[0].data();
    const keys = Object.keys(data).sort();
    if (keys.join(',') !== 'bookingHash,courtId,date,hour') throw new Error(`campos inesperados: ${keys}`);
    const everything = JSON.stringify(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
    if (everything.includes(A) || everything.includes('Maria') || everything.includes('31988123401')) {
      throw new Error('a trava pública não pode ter o código nem dados pessoais');
    }
    if (data.bookingHash === A) throw new Error('a trava guarda a impressão digital, não o código');
  });

  it('com o que é público (as travas), não dá para ler a reserva nem a prova', async () => {
    const snap = await getDocs(collection(anon(), `${V}/slots`));
    const hash = snap.docs[0].data().bookingHash;
    await assertFails(getDoc(doc(anon(), `bookings/${hash}`)));
    await assertFails(getDoc(doc(anon(), `${V}/proofs/${hash}`)));
    await assertFails(getDocs(collection(anon(), `${V}/proofs`)));
    // Nem o dono do espaço lê a prova.
    await assertFails(getDoc(doc(owner(), `${V}/proofs/${hash}`)));
  });

  it('com o hash público não dá para cancelar a reserva nem liberar o horário', async () => {
    const snap = await getDocs(collection(anon(), `${V}/slots`));
    const hash = snap.docs[0].data().bookingHash;
    const db = anon();
    await assertFails(deleteDoc(doc(db, `${V}/slots/${snap.docs[0].id}`)));
    await assertFails(deleteDoc(doc(db, `${V}/proofs/${hash}`)));
    const batch = writeBatch(db);
    batch.delete(doc(db, `${V}/slots/${snap.docs[0].id}`));
    batch.delete(doc(db, `${V}/proofs/${hash}`));
    await assertFails(batch.commit());
  });

  it('um palpite de código não encontra nada e não cancela nada', async () => {
    // Ler um código que não existe devolve documento vazio (nada a vazar).
    const miss = await assertSucceeds(getDoc(doc(anon(), `bookings/${CODE('Z')}`)));
    if (miss.exists()) throw new Error('o palpite não deveria existir');
    // Código de outro formato (os antigos, de 4 caracteres) nunca é legível.
    await assertFails(getDoc(doc(anon(), 'bookings/TN-AAAA')));
    await assertFails(updateDoc(doc(anon(), `bookings/${CODE('Z')}`), { status: 'cancelled', cancelledAt: serverTimestamp() }));
  });

  it('um documento antigo, com código curto, deixa de ser legível', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'bookings/TN-4K7Q'), { clientName: 'Antigo Cliente', clientPhone: '31988123401', status: 'active' });
    });
    await assertFails(getDoc(doc(anon(), 'bookings/TN-4K7Q')));
  });

  it('quem tem o código lê a própria reserva', async () => {
    const snap = await assertSucceeds(getDoc(doc(anon(), `bookings/${A}`)));
    if (snap.data().clientName !== 'Maria Souza') throw new Error('deveria devolver a reserva');
  });
});

describe('consultar e cancelar', () => {
  beforeEach(async () => {
    await createBooking(anon(), { code: A });
  });

  it('listar reservas é só do dono do espaço, filtrando pelo espaço dele', async () => {
    const mine = (db, venue) => getDocs(query(collection(db, 'bookings'), where('venueId', '==', venue)));
    await assertFails(mine(anon(), 'rali'));
    await assertFails(mine(stranger(), 'rali'));
    await assertFails(mine(otherOwner(), 'rali'));
    const snap = await assertSucceeds(mine(owner(), 'rali'));
    if (snap.size !== 1) throw new Error(`esperava 1 reserva, vieram ${snap.size}`);
    // Sem filtro, a consulta poderia trazer reservas de outros espaços.
    await assertFails(getDocs(collection(owner(), 'bookings')));
    await assertSucceeds(mine(otherOwner(), 'outra'));
  });

  it('o dono também lista só os dias de que precisa (filtro por período)', async () => {
    const week = (db, venue) => getDocs(query(
      collection(db, 'bookings'),
      where('venueId', '==', venue),
      where('date', '>=', plusDays(0)),
      where('date', '<=', plusDays(7)),
    ));
    const snap = await assertSucceeds(week(owner(), 'rali'));
    if (snap.size !== 1) throw new Error(`esperava 1 reserva, vieram ${snap.size}`);
    await assertFails(week(otherOwner(), 'rali'));
    await assertFails(week(anon(), 'rali'));
  });

  it('cancelar libera o horário, o bilhete e devolve o limite', async () => {
    await assertSucceeds(cancelBooking(anon(), A));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      if ((await getDoc(doc(db, `${V}/slots/${slotId('ouro', DATE, 16)}`))).exists()) throw new Error('a trava deveria ter sumido');
      if ((await getDoc(doc(db, `${V}/proofs/${sha(A)}`))).exists()) throw new Error('a prova deveria ter sumido');
      if ((await getDoc(doc(db, `bookings/${A}`))).data().status !== 'cancelled') throw new Error('a reserva deveria estar cancelada');
    });
    await assertSucceeds(createBooking(anon(), { code: B, phone: '31999990000', name: 'Joao Pereira' }));
  });

  it('cancelar duas vezes ou cancelar sem liberar tudo não vale', async () => {
    await cancelBooking(anon(), A);
    await assertFails(updateDoc(doc(anon(), `bookings/${A}`), { status: 'cancelled', cancelledAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(anon(), `bookings/${A}`), { status: 'active' }));
  });

  it('não dá para apagar a trava sem cancelar, nem mexer em outros campos', async () => {
    const db = anon();
    await assertFails(deleteDoc(doc(db, `${V}/slots/${slotId('ouro', DATE, 16)}`)));
    await assertFails(updateDoc(doc(db, `bookings/${A}`), { clientName: 'Outra Pessoa' }));
    await assertFails(updateDoc(doc(db, `bookings/${A}`), { status: 'cancelled', clientPhone: '11999999999', cancelledAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db, `bookings/${A}`), { status: 'cancelled', cancelledAt: new Date('2001-01-01') }));
    await assertFails(deleteDoc(doc(db, `bookings/${A}`)));
  });

  it('cancelar a reserva sem liberar a trava deixa o horário preso, mas só para o próprio cliente', async () => {
    // Quem cancela sem apagar a trava só prejudica a si mesmo; a trava segue
    // atrelada à reserva cancelada e pode ser apagada depois por quem tem o código.
    await assertSucceeds(updateDoc(doc(anon(), `bookings/${A}`), { status: 'cancelled', cancelledAt: serverTimestamp() }));
    await assertSucceeds(deleteDoc(doc(anon(), `${V}/slots/${slotId('ouro', DATE, 16)}`)));
  });
});

describe('bloqueios', () => {
  const data = { courtId: 'ouro', date: DATE, hour: 20 };
  const path = `${V}/blocks/${slotId('ouro', DATE, 20)}`;

  it('só o proprietário bloqueia e desbloqueia', async () => {
    await assertFails(setDoc(doc(anon(), path), data));
    await assertFails(setDoc(doc(stranger(), path), data));
    await assertSucceeds(setDoc(doc(owner(), path), data));
    await assertSucceeds(getDoc(doc(anon(), path)));
    await assertFails(deleteDoc(doc(anon(), path)));
    await assertSucceeds(deleteDoc(doc(owner(), path)));
  });

  it('o bloqueio público não carrega texto livre', async () => {
    await assertFails(setDoc(doc(owner(), path), { ...data, reason: 'Aula particular do João' }));
  });

  it('o motivo fica numa anotação que só o proprietário do espaço lê', async () => {
    const note = `${V}/blockNotes/${slotId('ouro', DATE, 20)}`;
    await assertSucceeds(setDoc(doc(owner(), note), { reason: 'Aula particular do João' }));
    await assertSucceeds(getDoc(doc(owner(), note)));
    await assertFails(getDoc(doc(anon(), note)));
    await assertFails(getDoc(doc(otherOwner(), note)));
    await assertFails(getDocs(collection(anon(), `${V}/blockNotes`)));
    await assertFails(setDoc(doc(anon(), note), { reason: 'x' }));
    await assertFails(setDoc(doc(otherOwner(), note), { reason: 'x' }));
    await assertFails(setDoc(doc(owner(), note), { reason: 'x'.repeat(201) }));
  });

  it('o dono de outro espaço não bloqueia horários daqui', async () => {
    await assertFails(setDoc(doc(otherOwner(), path), data));
    await assertSucceeds(setDoc(doc(owner(), path), data));
    await assertFails(deleteDoc(doc(otherOwner(), path)));
  });

  it('não bloqueia horário que já tem reserva', async () => {
    await createBooking(anon(), { code: A });
    await assertFails(setDoc(doc(owner(), `${V}/blocks/${slotId('ouro', DATE, 16)}`), { courtId: 'ouro', date: DATE, hour: 16 }));
  });
});

// utilitários

function assertDoc(snap) {
  if (!snap.exists()) throw new Error(`documento ${snap.ref.path} deveria existir`);
}

async function assert_rejects(promise) {
  try {
    await promise;
  } catch {
    return;
  }
  throw new Error('deveria ter sido recusado');
}
