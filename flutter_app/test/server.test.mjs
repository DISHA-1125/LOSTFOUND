import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, rmdir, unlink } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { crc32 } from 'node:zlib';
import test from 'node:test';

test('two clients exchange live messages and verify a private, single-use code', { timeout: 20_000 }, async () => {
  const directory = await mkdtemp(join(tmpdir(), 'silent-ping-test-'));
  const databasePath = join(directory, 'state.sqlite');
  const server = spawn(process.execPath, ['server.mjs'], {
    cwd: new URL('../', import.meta.url),
    env: { ...process.env, PORT: '0', SILENT_PING_DB: databasePath, SILENT_PING_LOCATION_LEASE_MS: '900' },
  });
  const exit = once(server, 'exit');
  const streamSignal = new AbortController();
  try {
    const [line] = await Promise.race([
      once(server.stdout, 'data'),
      exit.then(([code]) => { throw new Error(`Server exited with code ${code}`); }),
    ]);
    const port = /localhost:(\d+)/.exec(line.toString())[1];
    const origin = `http://127.0.0.1:${port}`;
    const stateURL = `${origin}/api/state`;
    assert.equal((await fetch(`${origin}/s/demo-bag/?src=qr`)).status, 200);
    assert.equal((await fetch(`${origin}/scan`)).status, 200);
    const json = { 'content-type': 'application/json' };
    const state = {
      locale: 'te', offlineQueue: [], pings: [], messages: [],
      landmarks: [{ id: 'lobby', name: 'Lobby' }],
      items: [{ id: 'bag', qrSlug: 'demo-bag', status: 'lost', escrowState: 'locked' }],
    };
    const initial = await fetch(stateURL);
    assert.equal((await fetch(stateURL, { method: 'PUT', headers: {
      ...json, 'x-workspace-revision': `W/${initial.headers.get('etag')}`,
    }, body: JSON.stringify(state) })).status, 200);

    const events = await fetch(`${origin}/api/events`, { signal: streamSignal.signal });
    const reader = events.body.pipeThrough(new TextDecoderStream()).getReader();
    const initialEvent = (await reader.read()).value;
    assert.match(initialEvent, /data: 1/);

    async function action(body, status = 200) {
      const response = await fetch(`${origin}/api/actions`, {
        method: 'POST', headers: json, body: JSON.stringify(body),
      });
      const result = await response.json();
      assert.equal(response.status, status, JSON.stringify(result));
      return result;
    }
    const key = 'cpid-23456789abcdefgh';
    const samplePhoto = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aAeQAAAAASUVORK5CYII=', 'base64');
    const sizedPhoto = size => {
      const padding = Buffer.alloc(size - samplePhoto.length, 32);
      padding.writeUInt32BE(padding.length - 12);
      padding.write('tEXtComment\0', 4);
      padding.writeUInt32BE(crc32(padding.subarray(4, -4)), padding.length - 4);
      return Buffer.concat([samplePhoto.subarray(0, -12), padding, samplePhoto.subarray(-12)]).toString('base64');
    };
    const proofPhoto = sizedPhoto(500_000);
    const submit = { action: 'submit', slug: 'demo-bag', key, landmark: 'Lobby',
      lat: 45, lng: -71, accuracyM: 10, capturedAt: Date.now(), proofPhoto };
    await action({ ...submit, proofPhoto: undefined }, 400);
    await action({ ...submit, proofPhoto: sizedPhoto(500_001) }, 400);
    await action({ ...submit, lat: undefined }, 400);
    await action({ ...submit, capturedAt: Date.now() - 360_000 }, 400);
    await action({ ...submit, proofPhoto: 'bm90LWEtcGhvdG8=' }, 400);
    assert.deepEqual((await (await fetch(stateURL)).json()).pings, []);
    const { pingId, otp } = await action(submit);
    assert.match(otp, /^\d{6}$/);
    const evidenceURL = `${origin}/api/evidence/${pingId}`;
    assert.equal((await (await fetch(evidenceURL)).json()).photo, proofPhoto);
    assert.equal((await action(submit)).pingId, pingId);
    assert.equal((await action({ ...submit, action: 'resume' })).otp, otp);
    await action({ ...submit, key: 'cpid-abcdefgh23456789' }, 409);
    await action({ action: 'set-landmark', pingId, key: 'wrong', landmark: 'Lobby' }, 403);
    await action({ action: 'set-landmark', pingId, key, landmark: null }, 400);
    await action({ action: 'set-landmark', pingId, key, landmark: 'Lobby' });
    const response = await fetch(stateURL);
    const visible = await response.json();
    assert.equal(visible.locale, 'te');
    assert.equal(visible.pings[0].otp, '');
    assert.equal(visible.pings[0].clientPingId, '');
    assert.equal(visible.pings[0].landmarkName, undefined);
    assert.equal(visible.pings[0].pickupLandmark, 'Lobby');
    assert.deepEqual(visible.landmarks, []);
    assert.equal(visible.pings[0].hasProofPhoto, true);
    assert.equal(visible.pings[0].proofPhoto, undefined);
    visible.pings[0].isResolved = true;
    visible.pings[0].hubStatus = 'COLLECTED';
    await fetch(stateURL, { method: 'PUT', headers: {
      ...json, 'if-match': response.headers.get('etag'),
    }, body: JSON.stringify(visible) });
    assert.equal((await (await fetch(stateURL)).json()).pings[0].isResolved, false);

    const finder = { action: 'message', pingId, role: 'FINDER', key,
      id: 'msg-23456789abcdefgh', body: 'It is at reception.' };
    await action({ ...finder, key: 'wrong' }, 403);
    await action(finder);
    await action(finder);
    const owner = { action: 'message', pingId, role: 'OWNER', id: 'msg-abcdefgh23456789', body: 'Thanks!' };
    const reply = await action(owner);
    assert.deepEqual(reply.state.messages.map((message) => message.body), ['It is at reception.', 'Thanks!']);
    let live = '';
    while (!live.includes('data: 5\n')) live += (await reader.read()).value;

    const position = { action: 'location-start', key, pingId,
      lat: 45.25, lng: -71.5, accuracy: 12, capturedAt: Date.now() };
    await action({ ...position, key: 'wrong' }, 403);
    await action({ ...position, lat: 150 }, 400);
    const sharing = await action(position);
    assert.equal(sharing.state.pings[0].liveLocation.lat, position.lat);
    while (!live.includes('data: location\n', live.indexOf('data: 5\n'))) {
      live += (await reader.read()).value;
    }
    const moved = await action({ ...position, action: 'location-update', shareId: sharing.shareId, lat: 45.35 });
    assert.equal(moved.state.pings[0].liveLocation.lat, 45.35);
    const locationDatabase = new DatabaseSync(databasePath);
    try {
      const stored = JSON.parse(locationDatabase.prepare('SELECT state FROM workspace').get().state);
      assert.equal(stored.pings[0].liveLocation, undefined);
      assert.equal(stored.pings[0].lat, submit.lat);
      assert.equal(stored.pings[0].landmarkName, undefined);
      assert.equal(stored.pings[0].pickupLandmark, undefined);
      assert.deepEqual(stored.landmarks, []);
    } finally {
      locationDatabase.close();
    }
    const stop = { action: 'location-stop', pingId, key, shareId: sharing.shareId };
    assert.equal((await action(stop)).state.pings[0].liveLocation, null);
    await action({ ...position, action: 'location-update', shareId: sharing.shareId }, 410);
    await action({ ...position, capturedAt: Date.now() });
    await new Promise(resolve => setTimeout(resolve, 1_000));
    assert.equal((await (await fetch(stateURL)).json()).pings[0].liveLocation, null);
    await action({ ...position, capturedAt: Date.now() });

    const shareCode = { action: 'share-code', pingId, key };
    await action({ ...shareCode, key: 'wrong' }, 403);
    const codeMessage = `Pickup code: ${otp}`;
    assert.equal((await action(shareCode)).state.messages.at(-1).body, codeMessage);
    assert.equal((await action(shareCode)).state.messages.filter(message => message.body === codeMessage).length, 1);
    assert.equal((await (await fetch(stateURL)).json()).messages.at(-1).body, codeMessage);

    const verify = { action: 'verify', pingId, role: 'HUB', code: otp };
    await action({ ...verify, code: '12345' }, 400);
    const wrong = otp === '111111' ? '222222' : '111111';
    await action({ ...verify, code: wrong }, 422);
    const verified = await action(verify);
    assert.equal(verified.state.pings[0].hubStatus, 'COLLECTED');
    assert.equal(verified.state.pings[0].liveLocation, null);
    assert.equal(verified.state.pings[0].landmarkName, null);
    assert.equal(verified.state.pings[0].pickupLandmark, null);
    assert.equal((await fetch(evidenceURL)).status, 404);
    assert.equal(verified.state.items[0].escrowState, 'released');
    assert.equal(verified.state.items[0].handedOver, true);
    assert.equal(verified.state.items[0].publicNote, '');
    assert.deepEqual(verified.state.messages, []);
    const afterHandoff = new DatabaseSync(databasePath);
    try {
      const stored = JSON.parse(afterHandoff.prepare('SELECT state FROM workspace').get().state);
      assert.deepEqual(stored.messages, []);
      assert.equal(stored.pings[0].landmarkName, undefined);
      assert.equal(stored.pings[0].otp, '');
      assert.equal(stored.pings[0].proofPhoto, null);
    } finally {
      afterHandoff.close();
    }
    await action(shareCode, 409);
    await action(verify, 409);
    await action({ ...owner, id: 'msg-2345abcdefgh6789' }, 409);

    const secondKey = 'cpid-abcdefgh23456789';
    await action({ ...submit, key: secondKey }, 409);
    await action(submit, 409);
    const completedResponse = await fetch(stateURL);
    const reopened = await completedResponse.json();
    reopened.items[0].status = 'lost';
    reopened.items[0].handedOver = false;
    reopened.items.push({ ...reopened.items[0], id: 'second-bag', qrSlug: 'second-bag' });
    assert.equal((await fetch(stateURL, { method: 'PUT', headers: {
      ...json, 'if-match': completedResponse.headers.get('etag'),
    }, body: JSON.stringify(reopened) })).status, 200);
    const afterUpdate = await (await fetch(stateURL)).json();
    assert.equal(afterUpdate.items[0].status, 'safe');
    assert.equal(afterUpdate.items[0].handedOver, true);
    await action({ ...submit, key: secondKey }, 409);
    const second = await action({ ...submit, slug: 'second-bag', key: secondKey });
    const secondVerify = { ...verify, pingId: second.pingId };
    const wrongSecond = second.otp === '111111' ? '222222' : '111111';
    for (let attempt = 1; attempt <= 5; attempt++) {
      await action({ ...secondVerify, code: wrongSecond }, attempt === 5 ? 429 : 422);
    }
    await action({ ...secondVerify, code: second.otp }, 429);

    const database = new DatabaseSync(databasePath);
    try {
      const raw = JSON.parse(database.prepare('SELECT state FROM workspace').get().state);
      raw.pings.find(ping => ping.id === second.pingId).expiresAt = Date.now() - 60_000;
      database.prepare('UPDATE workspace SET state = ?').run(JSON.stringify(raw));
    } finally {
      database.close();
    }
    await action({ ...secondVerify, code: second.otp }, 410);
    await action({ action: 'renew', pingId: second.pingId, key: 'wrong' }, 403);
    const renewed = await action({ action: 'renew', pingId: second.pingId, key: secondKey });
    assert.ok(renewed.expiresAt > Date.now());
    const edited = await action({ action: 'edit-item-details', itemId: 'second-bag',
      description: 'Blue canvas bag with a silver buckle', lastSeenPlace: 'Library entrance' });
    assert.equal(edited.state.items[1].lastSeenPlace, 'Library entrance');
    assert.equal(edited.state.items[1].publicNote, 'Blue canvas bag with a silver buckle');
    const refreshed = await (await fetch(stateURL)).json();
    assert.equal(refreshed.items[1].lastSeenPlace, 'Library entrance');
  } finally {
    streamSignal.abort();
    server.kill();
    await exit;
    await unlink(databasePath).catch(() => {});
    await rmdir(directory).catch(() => {});
  }
});
