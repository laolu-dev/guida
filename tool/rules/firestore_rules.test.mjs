// Checks firestore.rules in the local emulator. Run it from the project folder:
//   firebase emulators:exec --only firestore --project demo-guida \
//     "node --test tool/rules/firestore_rules.test.mjs"
// Projects that start with "demo-" can never reach real Firebase data.
import assert from 'node:assert/strict';
import { before, test } from 'node:test';

const host = process.env.FIRESTORE_EMULATOR_HOST;
assert.ok(host, 'Run this through firebase emulators:exec.');

const root = 'projects/demo-guida/databases/(default)/documents';
const url = `http://${host}/v1/${root}`;
const admin = { Authorization: 'Bearer owner' };
const token = [{ alg: 'none', typ: 'JWT' }, { sub: 'someone', user_id: 'someone', aud: 'demo-guida' }]
  .map((part) => Buffer.from(JSON.stringify(part)).toString('base64url'))
  .join('.');
const signedIn = { Authorization: `Bearer ${token}.` };

const encode = (value) => {
  if (value === null) return { nullValue: null };
  if (value instanceof Date) return { timestampValue: value.toISOString() };
  if (Array.isArray(value)) return { arrayValue: { values: value.map(encode) } };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'string') return { stringValue: value };
  if (Number.isInteger(value)) return { integerValue: String(value) };
  return { doubleValue: value };
};
const fields = (data) =>
  Object.fromEntries(Object.entries(data).map(([key, value]) => [key, encode(value)]));

const get = (path, headers = {}) => fetch(`${url}/${path}`, { headers });

const commit = (write, headers = {}) =>
  fetch(`${url}:commit`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...headers },
    body: JSON.stringify({ writes: [write] }),
  });

const set = (path, data, { headers, serverTime = [] } = {}) =>
  commit(
    {
      update: { name: `${root}/${path}`, fields: fields(data) },
      updateTransforms: serverTime.map((fieldPath) => ({
        fieldPath,
        setToServerValue: 'REQUEST_TIME',
      })),
    },
    headers,
  );
const remove = (path, headers) => commit({ delete: `${root}/${path}` }, headers);

const allowed = async (response, why) => {
  const { status } = await response;
  assert.equal(status, 200, why);
};
const refused = async (response, why) => {
  const { status } = await response;
  assert.equal(status, 403, why);
};

let count = 0;
const newId = () => `report-${String(count++).padStart(6, '0')}`;
const valid = {
  kind: 'wrongDirections',
  placeId: 'civil-office',
  routeId: 'from-sees-cabin',
  step: 3,
  note: 'The gate is closed.',
  appVersion: '3.0.0+2',
  createdAt: new Date('2026-12-18T09:00:00Z'),
};
const without = (...keys) =>
  Object.fromEntries(Object.entries(valid).filter(([key]) => !keys.includes(key)));
const send = (data, { id = newId(), headers } = {}) =>
  set(`reports/${id}`, data, { headers, serverTime: ['sentAt'] });

before(async () => {
  const paths = [
    'catalogue/meta', 'catalogue/buildings', 'catalogue/draft',
    'departments/civil', 'reports/report-existing', 'users/someone',
    'users/someone/saved/civil-office', 'departments/civil/private/notes',
  ];
  for (const path of paths) {
    await allowed(set(path, { name: 'x' }, { headers: admin }), path);
  }
});

test('anyone can read the published campus content', async () => {
  for (const path of ['catalogue/meta', 'catalogue/buildings', 'departments/civil', 'departments']) {
    await allowed(get(path), path);
  }
});

test('nothing else can be read', async () => {
  const paths = [
    'catalogue', 'catalogue/draft', 'reports', 'reports/report-existing',
    'users', 'users/someone', 'users/someone/saved/civil-office',
    'departments/civil/private/notes', 'other/thing',
  ];
  for (const path of paths) {
    await refused(get(path), path);
    await refused(get(path, signedIn), `${path}, signed in`);
  }
});

test('campus content cannot be changed from the app', async () => {
  for (const path of ['catalogue/meta', 'catalogue/buildings', 'catalogue/new', 'departments/civil', 'departments/new', 'users/someone', 'other/thing']) {
    for (const headers of [{}, signedIn]) {
      await refused(set(path, { name: 'changed' }, { headers }), path);
      await refused(remove(path, headers), `delete ${path}`);
    }
  }
});

test('a valid report can be sent', async () => {
  await allowed(send(valid), 'every field');
  await allowed(send(valid, { headers: signedIn }), 'signed in');
  await allowed(send(without('routeId', 'step', 'note')), 'place only');
  await allowed(send(without('placeId', 'routeId', 'step')), 'note only');
  await allowed(send(without('step')), 'no step');
  for (const kind of ['arrived', 'wrongDirections', 'movedOrClosed', 'missing', 'other']) {
    await allowed(send({ ...valid, kind }), kind);
  }
  await allowed(send({ ...valid, note: 'ọ'.repeat(500) }), 'longest note');
  await allowed(send({ ...valid, createdAt: new Date('2001-01-01') }), 'slow clock');
  await allowed(send({ ...valid, createdAt: new Date('2040-01-01') }), 'fast clock');
});

test('a report with missing or wrong fields is refused', async () => {
  const bad = {
    'no kind': without('kind'),
    'no version': without('appVersion'),
    'no created time': without('createdAt'),
    'no place or note': without('placeId', 'routeId', 'step', 'note'),
    'route without place': without('placeId', 'step'),
    'step without route': without('routeId'),
    'unknown kind': { ...valid, kind: 'spam' },
    'kind is a list': { ...valid, kind: ['missing'] },
    'empty note': { ...valid, note: '' },
    'long note': { ...valid, note: 'a'.repeat(501) },
    'note is a number': { ...valid, note: 5 },
    'note is null': { ...valid, note: null },
    'place with symbols': { ...valid, placeId: '../users' },
    'place with a new line': { ...valid, placeId: 'civil-office\n' },
    'long place': { ...valid, placeId: 'a'.repeat(81) },
    'place is a number': { ...valid, placeId: 1 },
    'route in capitals': { ...valid, routeId: 'ROUTE' },
    'step zero': { ...valid, step: 0 },
    'step too high': { ...valid, step: 201 },
    'step is a fraction': { ...valid, step: 1.5 },
    'step is text': { ...valid, step: '3' },
    'long version': { ...valid, appVersion: '1'.repeat(21) },
    'version with spaces': { ...valid, appVersion: '3 0' },
    'created time is text': { ...valid, createdAt: '2026-12-18' },
    'an extra field': { ...valid, email: 'a@example.com' },
  };
  for (const [why, data] of Object.entries(bad)) await refused(send(data), why);
});

test('the server sets the sending time', async () => {
  await refused(set(`reports/${newId()}`, valid), 'missing');
  await refused(set(`reports/${newId()}`, { ...valid, sentAt: new Date('2020-01-01') }), 'made up');
});

test('a report ID has a safe shape', async () => {
  for (const id of ['short', 'a'.repeat(41), 'has.dots.in.it']) {
    await refused(send(valid, { id }), id);
  }
});

test('a sent report cannot be changed or deleted', async () => {
  const id = newId();
  await allowed(send(valid, { id }), 'first time');
  for (const headers of [{}, signedIn]) {
    await refused(send({ ...valid, note: 'Changed' }, { id, headers }), 'change');
    await refused(remove(`reports/${id}`, headers), 'delete');
  }
});
