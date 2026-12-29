import { randomInt, randomUUID, timingSafeEqual } from 'node:crypto';

export function removeSavedLandmarks(state) {
  return {
    ...state,
    landmarks: [],
    pings: state.pings.map(({ landmarkName, ...ping }) => ping),
    offlineQueue: state.offlineQueue.map(({ landmarkName, ...entry }) => entry),
  };
}

export function retainCompletedItemRecord(state, slug) {
  const item = state.items.find(item => item.qrSlug === slug && item.status === 'safe');
  if (!item) return null;
  const reports = state.pings.filter(ping => ping.itemId === item.id);
  const completed = reports.find(ping => ping.isResolved && ping.hubStatus !== 'ABANDONED');
  if (!completed) return null;
  const ids = new Set(reports.map(ping => ping.id));
  return {
    ...state,
    pings: state.pings.flatMap(ping => {
      if (ping.id === completed.id) {
        return [{ id: ping.id, itemId: ping.itemId, createdAt: ping.createdAt,
          isResolved: true, hubStatus: ping.hubStatus, note: '', otp: '', clientPingId: '' }];
      }
      return ids.has(ping.id) ? [] : [ping];
    }),
    messages: state.messages.filter(message => !ids.has(message.pingId)),
    offlineQueue: state.offlineQueue.filter(entry => entry.qrSlug !== slug),
  };
}

export function createRecoveryApi(readState, saveState, locationLease = 25_000) {
  function reply(res, status, body, headers = {}) {
    res.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...headers });
    res.end(JSON.stringify(body));
  }

  const listeners = new Set();
  const liveLocations = new Map();
  const pickupLandmarks = new Map();

  const locationDuration = 15 * 60_000;
  const codeLifetime = 30 * 60_000;
  const lockout = 5 * 60_000;
  const cleanText = (value, length) => typeof value === 'string'
    ? value.trim().replace(/https?:\/\/\S+/gi, '[link removed]').slice(0, length) : '';

  class RequestError extends Error {
    constructor(status, message) {
      super(message);
      this.status = status;
    }
  }

  const handedOver = (state, item) => item.handedOver === true ||
    (item.status === 'safe' && state.pings.some(ping => ping.itemId === item.id &&
      ping.isResolved && ping.hubStatus !== 'ABANDONED'));
  const openReport = ping => !ping.isResolved && !ping.blocked;
  const profileAvatars = new Set([
    'person', 'paw', 'eye', 'flower', 'moon', 'star',
    'anika', 'miles', 'yuna', 'ravi', 'iris', 'eli',
  ]);
  const reportDetails = {
    note: '', landmarkName: null, lat: null, lng: null, accuracyM: null,
    photoPath: null, proofPhoto: null, otp: '', expiresAt: null, failures: 0, lockedUntil: null,
  };

  function photoDimensions(bytes) {
    if (bytes.length >= 45 && bytes.subarray(0, 8).equals(Buffer.from('89504e470d0a1a0a', 'hex')) &&
        bytes.toString('ascii', 12, 16) === 'IHDR' && bytes.toString('ascii', bytes.length - 8, bytes.length - 4) === 'IEND') {
      return [bytes.readUInt32BE(16), bytes.readUInt32BE(20)];
    }
    if (bytes.length < 16 || bytes[0] !== 0xff || bytes[1] !== 0xd8 ||
        bytes.at(-2) !== 0xff || bytes.at(-1) !== 0xd9) return [];
    for (let offset = 2; offset + 4 < bytes.length;) {
      if (bytes[offset++] !== 0xff) break;
      while (bytes[offset] === 0xff) offset++;
      const marker = bytes[offset++];
      if (marker === 0xda || offset + 2 > bytes.length) break;
      const length = bytes.readUInt16BE(offset);
      if (length < 2 || offset + length > bytes.length) break;
      if ([0xc0, 0xc1, 0xc2].includes(marker) && length >= 8) {
        return [bytes.readUInt16BE(offset + 5), bytes.readUInt16BE(offset + 3)];
      }
      offset += length;
    }
    return [];
  }

  function validateProof(input, now) {
    if (!Number.isFinite(input.lat) || Math.abs(input.lat) > 90 ||
        !Number.isFinite(input.lng) || Math.abs(input.lng) > 180 ||
        !Number.isSafeInteger(input.accuracyM) || input.accuracyM < 0 ||
        !Number.isSafeInteger(input.capturedAt) || input.capturedAt > now + 15_000 ||
        now - input.capturedAt > 5 * 60_000) {
      throw new RequestError(400, 'Capture a fresh GPS location before reporting this item.');
    }
    const photo = input.proofPhoto;
    const maxPhotoBytes = 500_000;
    if (typeof photo !== 'string' || photo.length > 4 * Math.ceil(maxPhotoBytes / 3) ||
        !/^[A-Za-z0-9+/]+={0,2}$/.test(photo)) {
      throw new RequestError(400, 'Add a JPEG or PNG photo up to 500 KB.');
    }
    const bytes = Buffer.from(photo, 'base64');
    if (bytes.length > maxPhotoBytes) {
      throw new RequestError(400, 'Add a JPEG or PNG photo up to 500 KB.');
    }
    const [width, height] = photoDimensions(bytes);
    if (bytes.toString('base64') !== photo || !width || !height || width > 4096 || height > 4096) {
      throw new RequestError(400, 'Add a valid JPEG or PNG photo.');
    }
    return photo;
  }

  function publicState(state, access) {
    const ownerAvatar = profileAvatars.has(state?.profileAvatar) ? state.profileAvatar : null;
    if (access.kind === 'finder') {
      const item = state?.items.find(item => item.qrSlug === access.slug);
      const completed = item && handedOver(state, item);
      const pings = item && access.key ? state.pings.filter(
        ping => ping.itemId === item.id && ping.clientPingId === access.key,
      ) : [];
      const ids = new Set(pings.map(ping => ping.id));
      const claimed = item && state.pings.some(ping =>
        ping.itemId === item.id && openReport(ping));
      state = {
        locale: 'en', items: item ? [{
          id: item.id, qrSlug: item.qrSlug, name: item.name, category: item.category,
          status: item.status, publicNote: completed ? '' : item.publicNote,
          bountyLabel: completed ? '' : item.bountyLabel,
          lastSeenPlace: completed ? '' : item.lastSeenPlace ?? '',
          escrowState: 'none', handedOver: completed,
          reportClaimed: !!claimed && !pings.some(openReport),
        }] : [],
        pings, messages: state?.messages.filter(message => ids.has(message.pingId)) ?? [],
        landmarks: [],
        landmarkNames: [],
      };
    }
    if (state == null) return null;
    const now = Date.now();
    const closed = new Set(state.pings.filter(ping => ping.isResolved).map(ping => ping.id));
    return {
      ...state,
      items: state.items.map(item => ({ ...item, handedOver: handedOver(state, item) })),
      landmarks: [],
      offlineQueue: [],
      messages: state.messages.filter(message => !closed.has(message.pingId))
        .map(({ pickupCodeExpiresAt, ...message }) => {
        if (pickupCodeExpiresAt == null) return message;
        const ping = state.pings.find(ping => ping.id === message.pingId);
        const expiresAt = ping && (ping.expiresAt ?? Date.parse(ping.createdAt) + codeLifetime);
        const available = ping && !ping.blocked && !ping.isResolved &&
          expiresAt === pickupCodeExpiresAt && now < expiresAt;
        return { ...message, body: available ? `Pickup code: ${ping.otp}` : 'Pickup code no longer available.' };
      }),
      pings: state.pings.map(({ otp, clientPingId, expiresAt, failures, lockedUntil, liveLocation, proofPhoto, landmarkName, finderName, finderAvatar, ...ping }) => {
        const share = liveLocations.get(ping.id);
        const visible = share && share.expiresAt > Date.now() && !ping.blocked && !ping.isResolved;
        const location = ping.isResolved
          ? { lat: null, lng: null, accuracyM: null, landmarkName: null, note: '', photoPath: null }
          : {};
        return { ...ping, ...location, otp: '', clientPingId: '',
          ownerName: openReport(ping) ? access.ownerName || null : null,
          finderName: openReport(ping) ? finderName || null : null,
          ownerAvatar: openReport(ping) ? ownerAvatar : null,
          finderAvatar: openReport(ping) && profileAvatars.has(finderAvatar) ? finderAvatar : null,
          pickupLandmark: access.kind === 'owner' && openReport(ping) &&
            pickupLandmarks.get(ping.id)?.expiresAt > now ? pickupLandmarks.get(ping.id).text : null,
          hasProofPhoto: access.kind === 'owner' && openReport(ping) && !!proofPhoto,
          liveLocation: visible ? share.point : null };
      }),
    };
  }

  function save(state, revision) {
    if (saveState.run(JSON.stringify(removeSavedLandmarks(state)), revision).changes !== 1) {
      throw new RequestError(412, 'Workspace changed since it was loaded');
    }
    const openPings = new Set(state.pings.filter(ping => !ping.isResolved && !ping.blocked).map(ping => ping.id));
    for (const pingId of liveLocations.keys()) {
      if (!openPings.has(pingId)) removeLocation(pingId);
    }
    for (const [pingId, share] of pickupLandmarks) {
      if (!openPings.has(pingId)) {
        clearTimeout(share.timer);
        pickupLandmarks.delete(pingId);
      }
    }
    publish(revision + 1);
  }

  function publish(revision) {
    for (const stream of listeners) stream.write(`data: ${revision}\n\n`);
  }

  function publishLocation() {
    publish('location');
  }

  function removeLocation(pingId) {
    const share = liveLocations.get(pingId);
    if (!share) return false;
    clearTimeout(share.timer);
    liveLocations.delete(pingId);
    return true;
  }

  function locationAction(res, state, revision, ping, input, now, access) {
    if (!input.key || input.key !== ping.clientPingId) {
      throw new RequestError(403, 'Finder session expired.');
    }
    const current = liveLocations.get(ping.id);
    if (input.action === 'location-stop') {
      if (current?.id === input.shareId && removeLocation(ping.id)) publishLocation();
      return reply(res, 200, { state: publicState(state, access) }, { ETag: `"${revision}"` });
    }
    if (ping.isResolved || ping.blocked) throw new RequestError(409, 'This handoff is closed.');
    const starting = input.action === 'location-start';
    if (!starting && (!current || current.id !== input.shareId || current.expiresAt <= now)) {
      throw new RequestError(410, 'Live location sharing has ended.');
    }
    const { lat, lng, accuracy, capturedAt } = input;
    if (!Number.isFinite(lat) || Math.abs(lat) > 90 || !Number.isFinite(lng) || Math.abs(lng) > 180 ||
        !Number.isFinite(accuracy) || accuracy < 0 || !Number.isSafeInteger(capturedAt) ||
        capturedAt > now + 30_000 || capturedAt < now - 60_000) {
      throw new RequestError(400, 'A recent location fix is required.');
    }
    if (starting) removeLocation(ping.id);
    const share = starting ? { id: randomUUID(), endsAt: now + locationDuration } : current;
    clearTimeout(share.timer);
    share.expiresAt = Math.min(share.endsAt, now + locationLease);
    share.point = { lat, lng, accuracy, capturedAt: Math.min(capturedAt, now), expiresAt: share.expiresAt };
    share.timer = setTimeout(() => {
      if (liveLocations.get(ping.id) === share && removeLocation(ping.id)) publishLocation();
    }, share.expiresAt - now);
    liveLocations.set(ping.id, share);
    publishLocation();
    return reply(res, 200, { shareId: share.id, endsAt: share.endsAt, state: publicState(state, access) }, {
      ETag: `"${revision}"`,
    });
  }

  function subscribe(res) {
    res.writeHead(200, {
      'Content-Type': 'text/event-stream',
      'Cache-Control': 'no-store',
      Connection: 'keep-alive',
    });
    res.write(`data: ${readState.get().revision}\n\n`);
    res.write('data: location\n\n');
    listeners.add(res);
    const heartbeat = setInterval(() => res.write(': keepalive\n\n'), 20_000);
    res.on('close', () => {
      clearInterval(heartbeat);
      listeners.delete(res);
    });
  }

  async function readJson(req) {
    if (req.headers.origin && req.headers.origin !== req.origin) {
      throw new RequestError(403, 'Invalid origin');
    }
    if (req.headers['content-type']?.split(';')[0] !== 'application/json') {
      throw new RequestError(415, 'Expected JSON');
    }

    let size = 0;
    const chunks = [];
    for await (const chunk of req.iterator({ destroyOnReturn: false })) {
      size += chunk.length;
      if (size > 2_000_000) {
        req.resume();
        throw new RequestError(413, 'Workspace is too large');
      }
      chunks.push(chunk);
    }
    try {
      const result = JSON.parse(Buffer.concat(chunks).toString('utf8'));
      if (!result || typeof result !== 'object' || Array.isArray(result)) throw new Error();
      return result;
    } catch {
      throw new RequestError(400, 'Invalid JSON');
    }
  }

  async function updateState(req, res, access) {
    const match = /^(?:W\/)?"(\d+)"$/.exec((req.headers['x-workspace-revision'] ?? req.headers['if-match'] ?? '').trim());
    if (!match) throw new RequestError(428, 'State revision required');
    const next = await readJson(req);
    const lists = ['items', 'pings', 'messages', 'offlineQueue', 'landmarks'];
    if (!['en', 'hi', 'ta', 'es', 'te', 'kn', 'ml'].includes(next.locale) ||
        !lists.every((key) => Array.isArray(next[key]) && next[key].every(
          (entry) => entry && typeof entry === 'object' &&
            (key === 'offlineQueue' || typeof entry.id === 'string')))) {
      throw new RequestError(400, 'Invalid workspace');
    }
    const prefix = access.workspace && access.workspace !== 'primary' ? `${access.workspace}_` : '';
    if (next.items.some(item => typeof item.qrSlug !== 'string' ||
        (prefix ? !item.qrSlug.startsWith(prefix) || !/^[a-z2-9]{6}$/.test(item.qrSlug.slice(prefix.length))
          : /^a[0-9a-f]{16}_/.test(item.qrSlug)))) {
      throw new RequestError(400, 'Invalid sticker tag for this workspace');
    }

    const { revision, state: raw } = readState.get();
    if (Number(match[1]) !== revision) throw new RequestError(412, 'Workspace changed since it was loaded');
    const current = JSON.parse(raw);
    if (current != null) {
      next.profileAvatar = current.profileAvatar ?? null;
      const previousItems = new Map(current.items.map(item => [item.id, item]));
      next.items = next.items.map(item => {
        const previous = previousItems.get(item.id);
        return previous && handedOver(current, previous)
          ? { ...previous, handedOver: true }
          : { ...item, handedOver: false,
              publishedAt: item.status === 'lost' && previous?.qrSlug === item.qrSlug ? previous.publishedAt ?? null : null };
      });
      const updates = new Map(next.pings.map(ping => [ping.id, ping]));
      const items = new Set(next.items.map(item => item.id));
      next.pings = current.pings.filter(ping => items.has(ping.itemId)).map(ping => {
        const update = updates.get(ping.id);
        if (!update) return ping;
        const hubStatus = !ping.isResolved && ['HELD', 'ABANDONED'].includes(update.hubStatus)
          ? update.hubStatus : ping.hubStatus;
        return {
          ...ping, hubStatus,
          blocked: ping.blocked || update.blocked === true,
          isResolved: ping.isResolved || hubStatus === 'ABANDONED',
        };
      });
      const pings = new Set(next.pings.map(ping => ping.id));
      next.messages = current.messages.filter(message => pings.has(message.pingId));
    } else {
      delete next.profileAvatar;
      next.pings = next.pings.map(ping => ({
        ...ping, otp: String(randomInt(100000, 1000000)), expiresAt: Date.now() + codeLifetime,
        clientPingId: '',
      }));
    }
    next.offlineQueue = [];
    save(next, revision);
    reply(res, 200, { saved: true }, { ETag: `"${revision + 1}"` });
  }

  async function act(req, res, access) {
    const input = await readJson(req);
    const { revision, state: raw } = readState.get();
    const state = JSON.parse(raw);
    if (!state) throw new RequestError(503, 'Workspace is starting. Try again.');
    let result = {};
    let changed = true;
    const now = Date.now();
    if (access.kind === 'finder') {
      const actions = ['submit', 'resume', 'renew', 'message', 'share-code', 'set-landmark', 'location-start', 'location-update', 'location-stop'];
      if (!access.key || !actions.includes(input.action) || input.key !== access.key ||
          (input.role != null && input.role !== 'FINDER') ||
          (input.slug != null && input.slug !== access.slug)) {
        throw new RequestError(403, 'This action requires an authorized session.');
      }
      if (input.pingId != null && !state.pings.some(ping =>
        ping.id === input.pingId && ping.clientPingId === access.key &&
        state.items.some(item => item.id === ping.itemId && item.qrSlug === access.slug))) {
        throw new RequestError(404, 'Handoff not found.');
      }
    }
    if (input.action === 'set-profile-avatar') {
      if (access.kind !== 'owner') throw new RequestError(403, 'Owner access required.');
      if (!profileAvatars.has(input.avatar)) throw new RequestError(400, 'Choose an available avatar.');
      state.profileAvatar = input.avatar;
    } else if (input.action === 'publish-lost-item') {
      if (access.kind !== 'owner' || !access.feedPublication) throw new RequestError(403, 'Owner access required.');
      const item = state.items.find(item => item.id === input.itemId);
      if (!item) throw new RequestError(404, 'Item not found.');
      if (input.published && (item.status !== 'lost' || handedOver(state, item))) {
        throw new RequestError(409, 'Mark the item lost before publishing it.');
      }
      item.publishedAt = input.published ? now : null;
    } else if (input.action === 'edit-item-details') {
      if (access.kind !== 'owner') throw new RequestError(403, 'Owner access required.');
      const item = state.items.find(item => item.id === input.itemId);
      if (!item) throw new RequestError(404, 'Item not found.');
      if (handedOver(state, item)) throw new RequestError(409, 'This item has already been handed over.');
      item.publicNote = cleanText(input.description, 500);
      item.lastSeenPlace = cleanText(input.lastSeenPlace, 180);
    } else if (input.action === 'submit' || input.action === 'resume') {
      if (input.action === 'submit' && access.ownerSignedIn) {
        throw new RequestError(403, 'Open the item link as a finder to report it.');
      }
      const item = state.items.find(item => item.qrSlug === input.slug &&
        (access.kind !== 'finder' || item.qrSlug === access.slug));
      if (!item) throw new RequestError(404, 'Item tag not found.');
      if (input.action === 'submit' && handedOver(state, item)) {
        throw new RequestError(409, 'This item has already been handed over.');
      }
      if (!/^cpid-[a-z0-9]{16}$/.test(input.key ?? '')) throw new RequestError(400, 'Invalid finder session.');
      let ping = state.pings.find(p => p.itemId === item.id && p.clientPingId === input.key);
      if (!ping) {
        if (access.kind === 'finder' && state.pings.filter(p => p.itemId === item.id &&
            now - Date.parse(p.createdAt) < 3600000).length >= 30) {
          throw new RequestError(429, 'Too many reports for this tag. Try again later.');
        }
        if (input.action === 'resume') throw new RequestError(404, 'Finder session not found.');
        if (state.pings.some(ping => ping.itemId === item.id && openReport(ping))) {
          throw new RequestError(409, 'A finder is already handling this item.');
        }
        const proofPhoto = validateProof(input, now);
        ping = {
          id: randomUUID(), itemId: item.id, clientPingId: input.key,
          otp: String(randomInt(100000, 1000000)), expiresAt: now + codeLifetime,
          createdAt: new Date(now).toISOString(), isResolved: false, hubStatus: 'NONE',
          lat: input.lat, lng: input.lng, accuracyM: input.accuracyM, proofPhoto,
          note: cleanText(input.note, 280),
          finderName: access.finderName || cleanText(input.finderName, 64),
          finderAvatar: profileAvatars.has(access.finderAvatar) ? access.finderAvatar : null,
        };
        state.pings.unshift(ping);
        if (Buffer.byteLength(JSON.stringify(state)) > 1_850_000) {
          throw new RequestError(503, 'Photo storage is temporarily full. Try again after pending handoffs are completed.');
        }
        item.status = 'foundPending';
        item.publishedAt = null;
      } else {
        changed = false;
      }
      result = { pingId: ping.id, otp: ping.otp, expiresAt: ping.expiresAt };
    } else {
      const ping = state.pings.find(p => p.id === input.pingId);
      if (!ping) throw new RequestError(404, 'Handoff not found.');
      if (['location-start', 'location-update', 'location-stop'].includes(input.action)) {
        return locationAction(res, state, revision, ping, input, now, access);
      }
      if (input.action === 'set-landmark') {
        if (!input.key || ping.clientPingId !== input.key) throw new RequestError(403, 'Finder session expired.');
        if (!openReport(ping)) throw new RequestError(409, 'This conversation is closed.');
        const text = cleanText(input.landmark, 180);
        if (!text) throw new RequestError(400, 'Enter a pickup landmark.');
        clearTimeout(pickupLandmarks.get(ping.id)?.timer);
        const share = { text, expiresAt: now + locationDuration };
        share.timer = setTimeout(() => {
          if (pickupLandmarks.get(ping.id) === share) {
            pickupLandmarks.delete(ping.id);
            publishLocation();
          }
        }, locationDuration);
        share.timer.unref?.();
        pickupLandmarks.set(ping.id, share);
        publishLocation();
        changed = false;
      } else if (input.action === 'share-code') {
        if (!input.key || ping.clientPingId !== input.key) {
          throw new RequestError(403, 'Finder session expired.');
        }
        if (ping.blocked || ping.isResolved) throw new RequestError(409, 'This conversation is closed.');
        const expiresAt = ping.expiresAt ?? Date.parse(ping.createdAt) + codeLifetime;
        if (!Number.isFinite(expiresAt) || now >= expiresAt || !/^\d{6}$/.test(ping.otp ?? '')) {
          throw new RequestError(410, 'Code expired. Get a new code before sharing.');
        }
        changed = !state.messages.some(message => message.pingId === ping.id &&
          message.pickupCodeExpiresAt === expiresAt);
        if (changed) {
          state.messages.push({ id: randomUUID(), pingId: ping.id, senderRole: 'FINDER',
            body: '', pickupCodeExpiresAt: expiresAt, createdAt: new Date(now).toISOString() });
        }
      } else if (input.action === 'message') {
        if (ping.blocked || ping.isResolved) throw new RequestError(409, 'This conversation is closed.');
        if (input.role !== 'OWNER' && (input.role !== 'FINDER' || !input.key || ping.clientPingId !== input.key)) {
          throw new RequestError(403, 'Finder session expired.');
        }
        const body = cleanText(input.body, 1000);
        if (!body) throw new RequestError(400, 'Enter a message.');
        const id = input.id;
        if (typeof id !== 'string' || !/^msg-[a-z0-9]{16}$/.test(id)) {
          throw new RequestError(400, 'Invalid message ID.');
        }
        if (state.messages.some(message => message.id === id)) {
          changed = false;
        } else {
          state.messages.push({ id, pingId: ping.id, senderRole: input.role, body,
            createdAt: new Date(now).toISOString() });
        }
      } else if (input.action === 'verify') {
        if (!['OWNER', 'HUB'].includes(input.role)) throw new RequestError(400, 'Invalid verifier.');
        if (ping.isResolved) throw new RequestError(409, 'This handoff is already closed.');
        if (typeof input.code !== 'string' || !/^\d{6}$/.test(input.code)) {
          throw new RequestError(400, 'Enter the six-digit code.');
        }
        const expiresAt = ping.expiresAt ?? Date.parse(ping.createdAt) + codeLifetime;
        if (!Number.isFinite(expiresAt) || now >= expiresAt) {
          throw new RequestError(410, 'Code expired. Ask the finder for a new code.');
        }
        if (now < (ping.lockedUntil ?? 0)) throw new RequestError(429, 'Too many attempts. Try again in five minutes.');
        if (!/^\d{6}$/.test(ping.otp ?? '') ||
            !timingSafeEqual(Buffer.from(ping.otp), Buffer.from(input.code))) {
          ping.failures = (ping.failures ?? 0) + 1;
          if (ping.failures >= 5) {
            ping.lockedUntil = now + lockout;
            ping.failures = 0;
          }
          save(state, revision);
          throw new RequestError(ping.lockedUntil > now ? 429 : 422,
            ping.lockedUntil > now ? 'Too many attempts. Try again in five minutes.' : 'Incorrect code.');
        }
        ping.isResolved = true;
        if (input.role === 'HUB') ping.hubStatus = 'COLLECTED';
        const cleared = new Set();
        for (const report of state.pings) {
          if (report.itemId !== ping.itemId) continue;
          if (!report.isResolved) report.hubStatus = 'ABANDONED';
          Object.assign(report, reportDetails, { isResolved: true });
          delete report.finderName;
          delete report.finderAvatar;
          cleared.add(report.id);
        }
        state.messages = state.messages.filter(message => !cleared.has(message.pingId));
        const item = state.items.find(item => item.id === ping.itemId);
        if (item) {
          item.status = 'safe';
          item.handedOver = true;
          item.lastSeenPlace = '';
          item.publicNote = '';
          if (item.escrowState === 'locked') item.escrowState = 'released';
        }
      } else if (input.action === 'renew') {
        if (!input.key || ping.clientPingId !== input.key) throw new RequestError(403, 'Finder session expired.');
        if (ping.isResolved) throw new RequestError(409, 'This handoff is already closed.');
        if (now < ping.expiresAt) throw new RequestError(409, 'The current code is still valid.');
        ping.otp = String(randomInt(100000, 1000000));
        ping.expiresAt = now + codeLifetime;
        result = { otp: ping.otp, expiresAt: ping.expiresAt };
      } else {
        throw new RequestError(400, 'Unknown action.');
      }
    }
    if (changed) save(state, revision);
    reply(res, 200, { ...result, state: publicState(state, access) }, { ETag: `"${revision + Number(changed)}"` });
  }

  async function handleApi(req, res, pathname, access = { kind: 'owner' }) {
    try {
      if (pathname === '/api/health' && req.method === 'GET') {
        readState.get();
        return reply(res, 200, { status: 'ok' });
      }
      if (pathname === '/api/events' && req.method === 'GET') return subscribe(res);
      if (pathname === '/api/actions' && req.method === 'POST') return await act(req, res, access);
      const evidence = /^\/api\/evidence\/([a-f0-9-]+)$/.exec(pathname);
      if (evidence && req.method === 'GET') {
        if (access.kind !== 'owner') throw new RequestError(403, 'Owner access required.');
        const state = JSON.parse(readState.get().state);
        const report = state?.pings.find(ping => ping.id === evidence[1] && openReport(ping));
        if (!report?.proofPhoto) throw new RequestError(404, 'Photo not available.');
        return reply(res, 200, { photo: report.proofPhoto });
      }
      if (pathname === '/api/state') {
        if (req.method === 'PUT') {
          if (access.kind === 'finder') throw new RequestError(403, 'Owner access required.');
          return await updateState(req, res, access);
        }
        if (req.method !== 'GET') return reply(res, 405, { error: 'Use GET or PUT' });
        const { revision, state } = readState.get();
        return reply(res, 200, publicState(JSON.parse(state), access), { ETag: `"${revision}"` });
      }
      reply(res, 404, { error: 'Not found' });
    } catch (error) {
      if (error instanceof RequestError) return reply(res, error.status, { error: error.message });
      throw error;
    }
  }

  return handleApi;
}
