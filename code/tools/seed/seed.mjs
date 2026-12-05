// Preenche o banco local (Firebase Emulator Suite) com um espaço de exemplo.
//
// Uso, dentro de code/:
//   1. firebase emulators:start --only auth,firestore
//   2. node tools/seed/seed.mjs            (em outro terminal)
//   3. flutter run -d chrome --dart-define=EMULADOR=true
//
// O script só fala com os emuladores em 127.0.0.1. Ele apaga o que houver no
// banco local e grava tudo de novo, então pode ser executado várias vezes.
// Os documentos seguem o mesmo formato que o app grava (ver
// lib/features/booking/data/firestore_paths.dart).

import { createHash, randomInt } from 'node:crypto';

const PROJECT = 'rali-4d19d';
const FIRESTORE = 'http://127.0.0.1:8085';
const AUTH = 'http://127.0.0.1:9099';
const DOCS = `${FIRESTORE}/v1/projects/${PROJECT}/databases/(default)/documents`;
// "Bearer owner" é o acesso de administrador dos emuladores: ignora as regras.
const ADMIN = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };

// Conta de teste do proprietário (só existe no emulador).
const OWNER_EMAIL = 'dono@rali.app';
const OWNER_PASSWORD = 'rali-local-123';

const VENUE_ID = 'arena-ouro-preto';
const VENUE = {
  name: 'Arena Ouro Preto',
  address: 'Rua do Bosque, 240, Ouro Preto/MG',
};
const COURTS = [
  { id: 'ouro', name: 'Ouro', surface: 'saibro' },
  { id: 'pedra-sabao', name: 'Pedra-sabão', surface: 'rapido' },
  { id: 'itacolomi', name: 'Itacolomi', surface: 'grama' },
];

// ---------------------------------------------------------------- utilitários

async function call(url, options = {}) {
  let response;
  try {
    response = await fetch(url, options);
  } catch {
    console.error('Não encontrei os emuladores. Rode antes, dentro de code/:');
    console.error('  firebase emulators:start --only auth,firestore');
    process.exit(1);
  }
  if (!response.ok) {
    throw new Error(`${options.method ?? 'GET'} ${url}: ${response.status} ${await response.text()}`);
  }
  return response.json();
}

// Converte um objeto JS para o formato de campos da API REST do Firestore.
function toFields(data) {
  const fields = {};
  for (const [key, value] of Object.entries(data)) {
    if (value instanceof Date) fields[key] = { timestampValue: value.toISOString() };
    else if (typeof value === 'boolean') fields[key] = { booleanValue: value };
    else if (Number.isInteger(value)) fields[key] = { integerValue: String(value) };
    else fields[key] = { stringValue: String(value) };
  }
  return { fields };
}

function setDoc(path, data) {
  return call(`${DOCS}/${path}`, {
    method: 'PATCH',
    headers: ADMIN,
    body: JSON.stringify(toFields(data)),
  });
}

const pad = (n) => String(n).padStart(2, '0');
// 2026-12-04 (data local, como no app).
const dateKey = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const addDays = (d, n) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);

const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
// TN-XXXX-XXXX-XXXX-XXXX, como BookingPolicy.generateCode.
function newCode() {
  const body = Array.from({ length: 16 }, () => ALPHABET[randomInt(ALPHABET.length)]).join('');
  return `TN-${body.match(/.{4}/g).join('-')}`;
}
const sha256 = (text) => createHash('sha256').update(text, 'utf8').digest('hex');

// -------------------------------------------------------------------- passos

async function clear() {
  await call(`${FIRESTORE}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, {
    method: 'DELETE',
  });
  await call(`${AUTH}/emulator/v1/projects/${PROJECT}/accounts`, { method: 'DELETE' });
}

async function createOwner() {
  const user = await call(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=local`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: OWNER_EMAIL, password: OWNER_PASSWORD, returnSecureToken: true }),
  });
  // E-mail já confirmado, como exige a regra de publicar o espaço.
  await call(`${AUTH}/identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts:update`, {
    method: 'POST',
    headers: ADMIN,
    body: JSON.stringify({ localId: user.localId, emailVerified: true }),
  });
  return user.localId;
}

// Grava uma reserva ativa do jeito que FirestoreBookingRepository.createBooking
// grava: reserva, trava do horário, bilhete do dia e prova.
async function book({ court, date, hour, name, phone }) {
  const code = newCode();
  const hash = sha256(code);
  const day = dateKey(date);
  const slotId = `${court.id}_${day.replaceAll('-', '')}_${pad(hour)}`;
  const ticket = tickets.get(`${phone}_${day}`) ?? 1;
  tickets.set(`${phone}_${day}`, ticket + 1);
  const ticketId = `${phone}_${day.replaceAll('-', '')}_${ticket}`;
  const slot = { courtId: court.id, date: day, hour };

  await setDoc(`bookings/${code}`, {
    ...slot,
    venueId: VENUE_ID,
    venueName: VENUE.name,
    courtName: court.name,
    surface: court.surface,
    clientName: name,
    clientPhone: phone,
    status: 'active',
    createdAt: new Date(),
  });
  await setDoc(`venues/${VENUE_ID}/slots/${slotId}`, { ...slot, bookingHash: hash });
  await setDoc(`venues/${VENUE_ID}/clientDays/${ticketId}`, {
    phone,
    date: day,
    n: ticket,
    bookingHash: hash,
  });
  await setDoc(`venues/${VENUE_ID}/proofs/${hash}`, { token: code, ...slot, phone, ticketId });
  return { code, court: court.name, day, hour, name };
}

// Reserva cancelada: fica só o documento da reserva, com status "cancelled".
async function cancelled({ court, date, hour, name, phone }) {
  const code = newCode();
  await setDoc(`bookings/${code}`, {
    courtId: court.id,
    date: dateKey(date),
    hour,
    venueId: VENUE_ID,
    venueName: VENUE.name,
    courtName: court.name,
    surface: court.surface,
    clientName: name,
    clientPhone: phone,
    status: 'cancelled',
    createdAt: new Date(),
    cancelledAt: new Date(),
  });
  return { code, court: court.name, day: dateKey(date), hour, name };
}

async function block({ court, date, hour, reason }) {
  const day = dateKey(date);
  const id = `${court.id}_${day.replaceAll('-', '')}_${pad(hour)}`;
  await setDoc(`venues/${VENUE_ID}/blocks/${id}`, { courtId: court.id, date: day, hour });
  if (reason) await setDoc(`venues/${VENUE_ID}/blockNotes/${id}`, { reason });
}

// ---------------------------------------------------------------------- dados

const tickets = new Map();
const [ouro, pedraSabao, itacolomi] = COURTS;
const now = new Date();
const today = addDays(now, 0);
const tomorrow = addDays(now, 1);
const afterTomorrow = addDays(now, 2);

await clear();
const uid = await createOwner();

await setDoc(`venues/${VENUE_ID}`, { ...VENUE, ownerUid: uid, createdAt: now, published: true });
await setDoc(`admins/${uid}`, { venueId: VENUE_ID });
for (const [order, court] of COURTS.entries()) {
  await setDoc(`venues/${VENUE_ID}/courts/${court.id}`, {
    name: court.name,
    surface: court.surface,
    active: true,
    order,
  });
}

const created = [];
// Hoje, só nos horários que ainda não passaram (o último começa às 21h).
const nextHour = now.getHours() + 1;
if (nextHour <= 21) {
  created.push(await book({ court: ouro, date: today, hour: nextHour, name: 'Ana Ribeiro', phone: '31988120001' }));
}
if (nextHour + 1 <= 21) {
  created.push(await book({ court: itacolomi, date: today, hour: nextHour + 1, name: 'Bruno Carvalho', phone: '31988120002' }));
}
created.push(await book({ court: ouro, date: tomorrow, hour: 9, name: 'Carla Mendes', phone: '31988120003' }));
// Diego tem duas reservas no mesmo dia: usa os bilhetes _1 e _2 (o limite).
created.push(await book({ court: pedraSabao, date: tomorrow, hour: 18, name: 'Diego Souza', phone: '31988120004' }));
created.push(await book({ court: pedraSabao, date: tomorrow, hour: 19, name: 'Diego Souza', phone: '31988120004' }));
created.push(await book({ court: itacolomi, date: tomorrow, hour: 20, name: 'Ana Ribeiro', phone: '31988120001' }));
created.push(await book({ court: ouro, date: afterTomorrow, hour: 17, name: 'Fernanda Alves', phone: '31988120006' }));
const gone = await cancelled({ court: ouro, date: tomorrow, hour: 10, name: 'Eduardo Lima', phone: '31988120005' });
await block({ court: itacolomi, date: tomorrow, hour: 7, reason: 'Manutenção da grama' });
await block({ court: itacolomi, date: tomorrow, hour: 8 });

// ---------------------------------------------------------------------- resumo

console.log('Banco local preenchido.\n');
console.log(`Espaço: ${VENUE.name} (/e/${VENUE_ID}), quadras ${COURTS.map((c) => c.name).join(', ')}`);
console.log(`Proprietário: ${OWNER_EMAIL} / ${OWNER_PASSWORD}\n`);
console.log('Reservas ativas (use o código em "Minhas reservas"):');
for (const b of created) console.log(`  ${b.code}  ${b.day} ${pad(b.hour)}h  ${b.court.padEnd(11)}  ${b.name}`);
console.log('Reserva cancelada:');
console.log(`  ${gone.code}  ${gone.day} ${pad(gone.hour)}h  ${gone.court.padEnd(11)}  ${gone.name}`);
console.log('\nVer o banco: http://127.0.0.1:4000/firestore');
console.log('Abrir o app: flutter run -d chrome --dart-define=EMULADOR=true');
