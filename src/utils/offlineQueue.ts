import type { QueuedPing } from '../types/silentPing';

const DB_NAME = 'silent-ping-offline-db';
const DB_VERSION = 1;
const STORE_NAME = 'queued_pings';
const RETENTION_MS = 7 * 24 * 60 * 60 * 1000; // FR-3.6: 7-day retention limit

function openDatabase(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB unavailable'));
      return;
    }
    const req = indexedDB.open(DB_NAME, DB_VERSION);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_NAME)) {
        db.createObjectStore(STORE_NAME, { keyPath: 'clientPingId' });
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error ?? new Error('Failed to open IndexedDB'));
  });
}

export async function enqueueOfflinePing(ping: QueuedPing): Promise<void> {
  const db = await openDatabase();
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(STORE_NAME, 'readwrite');
    tx.objectStore(STORE_NAME).put(ping);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error ?? new Error('Failed to enqueue ping'));
  });
  db.close();
}

export async function listOfflinePings(): Promise<QueuedPing[]> {
  try {
    const db = await openDatabase();
    const items = await new Promise<QueuedPing[]>((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      const store = tx.objectStore(STORE_NAME);
      const req = store.getAll();
      req.onsuccess = () => {
        const all = (req.result as QueuedPing[]) ?? [];
        const cutoff = Date.now() - RETENTION_MS;
        const fresh: QueuedPing[] = [];
        for (const item of all) {
          if (new Date(item.createdAt).getTime() < cutoff) {
            store.delete(item.clientPingId);
          } else {
            fresh.push(item);
          }
        }
        fresh.sort((a, b) => a.createdAt.localeCompare(b.createdAt));
        resolve(fresh);
      };
      req.onerror = () => reject(req.error ?? new Error('Failed to read queue'));
    });
    db.close();
    return items;
  } catch {
    return [];
  }
}

export async function removeOfflinePing(clientPingId: string): Promise<void> {
  try {
    const db = await openDatabase();
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      tx.objectStore(STORE_NAME).delete(clientPingId);
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error ?? new Error('Failed to remove queued ping'));
    });
    db.close();
  } catch {
    // Ignore storage unavailability
  }
}

export async function updateOfflinePingStatus(
  clientPingId: string,
  status: QueuedPing['status']
): Promise<void> {
  try {
    const db = await openDatabase();
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      const store = tx.objectStore(STORE_NAME);
      const getReq = store.get(clientPingId);
      getReq.onsuccess = () => {
        const record = getReq.result as QueuedPing | undefined;
        if (record) {
          record.status = status;
          record.attempts += status === 'SYNCING' ? 1 : 0;
          store.put(record);
        }
      };
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error ?? new Error('Failed to update queued ping'));
    });
    db.close();
  } catch {
    // Ignore storage unavailability
  }
}
