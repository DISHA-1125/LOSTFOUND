import assert from 'node:assert/strict';
import test from 'node:test';
import { createRecoveryApi, removeSavedLandmarks, retainCompletedItemRecord } from '../recovery-api.mjs';

test('historical cleanup keeps only the selected item’s verified handoff record', () => {
  const item = { id: 'bottle', qrSlug: 'test-bottle', status: 'safe' };
  const completed = { id: 'verified', itemId: item.id, isResolved: true, hubStatus: 'NONE',
    createdAt: '2026-12-16T04:59:00Z', note: 'Pickup details', landmarkName: 'Lobby',
    lat: 12, lng: 76, clientPingId: 'old-finder', otp: '123456' };
  const duplicate = { id: 'old-report', itemId: item.id, note: 'Old pickup details' };
  const unrelated = { id: 'other-report', itemId: 'other', note: 'Keep this report' };
  const messages = [completed, duplicate, unrelated].map(ping => ({ pingId: ping.id, body: ping.note }));
  const state = { items: [item], pings: [completed, duplicate, unrelated], messages,
    landmarks: [{ name: 'Lobby' }], offlineQueue: [] };
  assert.equal(retainCompletedItemRecord(state, 'different-tag'), null);
  assert.equal(retainCompletedItemRecord({ ...state, items: [{ ...item, status: 'lost' }] }, item.qrSlug), null);
  const cleaned = retainCompletedItemRecord(state, item.qrSlug);
  assert.deepEqual(cleaned.pings, [{ id: completed.id, itemId: item.id,
    createdAt: completed.createdAt, isResolved: true, hubStatus: 'NONE',
    note: '', otp: '', clientPingId: '' }, unrelated]);
  assert.deepEqual(cleaned.messages, [messages[2]]);
  assert.deepEqual(cleaned.landmarks, state.landmarks);
  const withoutLandmarks = removeSavedLandmarks(state);
  assert.deepEqual(withoutLandmarks.landmarks, []);
  assert.equal(withoutLandmarks.pings[0].landmarkName, undefined);
  assert.deepEqual(withoutLandmarks.messages, state.messages);
  assert.deepEqual(retainCompletedItemRecord(cleaned, item.qrSlug), cleaned);
});

test('a public finder sees only the tagged item and their own conversation', async () => {
  const items = [
    { id: 'bag', qrSlug: 'bag-tag', name: 'Bag', category: 'Bag', status: 'lost',
      publicNote: 'Blue bag', lastSeenPlace: 'Lobby' },
    { id: 'keys', qrSlug: 'keys-tag', name: 'Keys', category: 'Other', status: 'lost', publicNote: 'Desk' },
  ];
  const pings = [
    { id: 'first', itemId: 'bag', clientPingId: 'finder-one', otp: '123456' },
    { id: 'second', itemId: 'bag', clientPingId: 'finder-two', otp: '456789',
      isResolved: true, lat: 12, lng: 76, accuracyM: 10, landmarkName: 'Lobby' },
  ];
  const messages = pings.map(ping => ({ pingId: ping.id, body: ping.id }));
  const landmarks = [{ name: 'Lobby', zone: 'Reception', lat: 12, lng: 76 }];
  const state = JSON.stringify({ locale: 'en', items, pings, messages, landmarks, offlineQueue: [] });
  const api = createRecoveryApi({ get: () => ({ revision: 1, state }) }, {
    run() { throw new Error('This test must not write the workspace.'); },
  });

  function request(method, path, access, payload) {
    return new Promise((resolve, reject) => {
      let status;
      const req = {
        method, headers: { 'content-type': 'application/json' },
        iterator: () => [Buffer.from(JSON.stringify(payload))],
      };
      const res = {
        writeHead(code) { status = code; },
        end(body) { resolve({ status, body: JSON.parse(body) }); },
      };
      api(req, res, path, access).catch(reject);
    });
  }

  const access = { kind: 'finder', slug: 'bag-tag', key: 'finder-one' };
  assert.equal((await request('POST', '/api/actions', access, {
    action: 'edit-item-details', itemId: 'bag', description: 'Other description',
    lastSeenPlace: 'Other location', key: access.key,
  })).status, 403);
  assert.equal((await request('GET', '/api/evidence/00000000-0000-4000-8000-000000000000', access)).status, 403);
  assert.equal((await request('POST', '/api/actions', { ...access, ownerSignedIn: true }, {
    action: 'submit', slug: 'bag-tag', key: access.key,
  })).status, 403);
  const result = await request('GET', '/api/state', access);
  assert.deepEqual(result.body.items.map(item => item.id), ['bag']);
  assert.equal(result.body.items[0].escrowState, 'none');
  assert.equal(result.body.items[0].lastSeenPlace, 'Lobby');
  assert.equal(result.body.items[0].publicNote, 'Blue bag');
  assert.deepEqual(result.body.pings.map(ping => ping.id), ['first']);
  assert.deepEqual(result.body.messages.map(message => message.body), ['first']);
  assert.equal(result.body.pings[0].otp, '');
  assert.equal(result.body.pings[0].clientPingId, '');
  assert.deepEqual(result.body.landmarkNames, []);
  assert.equal(result.body.pings[0].pickupLandmark, null);
  assert.deepEqual(result.body.landmarks, []);
  const visitor = await request('GET', '/api/state', { ...access, key: null });
  assert.equal(visitor.body.items[0].reportClaimed, true);
  assert.deepEqual(visitor.body.messages, []);
  assert.deepEqual(visitor.body.landmarkNames, []);
  const closed = await request('GET', '/api/state', { ...access, key: 'finder-two' });
  assert.equal(closed.body.pings[0].isResolved, true);
  assert.equal(closed.body.pings[0].landmarkName, null);
  assert.deepEqual(closed.body.messages, []);
  assert.deepEqual(closed.body.landmarkNames, []);
  assert.deepEqual([closed.body.pings[0].lat, closed.body.pings[0].lng,
    closed.body.pings[0].accuracyM, closed.body.pings[0].liveLocation], [null, null, null, null]);
  assert.equal((await request('GET', '/api/state', { ...access, key: null })).body.pings.length, 0);
  assert.equal((await request('PUT', '/api/state', access, {})).status, 403);
  assert.equal((await request('POST', '/api/actions', access, {
    action: 'verify', role: 'HUB', pingId: 'first', key: access.key, code: '123456',
  })).status, 403);
  assert.equal((await request('POST', '/api/actions', access, {
    action: 'message', role: 'FINDER', pingId: 'second', key: access.key, body: 'Cross-session write',
  })).status, 404);
  assert.equal((await request('POST', '/api/actions', access, {
    action: 'share-code', pingId: 'second', key: access.key,
  })).status, 404);
  for (const role of ['OWNER', 'HUB']) {
    assert.equal((await request('POST', '/api/actions', access, {
      action: 'message', role, pingId: 'first', key: access.key, body: 'Impersonated sender',
    })).status, 403);
  }
});
