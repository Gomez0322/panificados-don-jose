"use strict";
// Firestore en memoria con el subconjunto de la API que usa el backend.
// - Las transacciones se serializan (modelan el aislamiento de Firestore).
// - Leer después de escribir dentro de una transacción lanza error, como en el real.
const { Timestamp } = require("firebase-admin/firestore");

function clone(value) {
  if (Array.isArray(value)) return value.map(clone);
  if (value && typeof value === "object" && Object.getPrototypeOf(value) === Object.prototype) {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, clone(v)]));
  }
  return value; // Timestamp, primitivos…
}

function assertNoUndefined(value, path = "") {
  if (value === undefined) throw new Error(`Valor undefined en ${path}`);
  if (value && typeof value === "object" && Object.getPrototypeOf(value) === Object.prototype) {
    for (const [k, v] of Object.entries(value)) assertNoUndefined(v, `${path}.${k}`);
  }
}

class DocSnap {
  constructor(ref, data) { this.ref = ref; this.id = ref.id; this._data = data; }
  get exists() { return this._data !== undefined; }
  data() { return this._data === undefined ? undefined : clone(this._data); }
}

class DocRef {
  constructor(db, collection, id) { this.db = db; this.collection = collection; this.id = id; this.path = `${collection}/${id}`; }
  async get() { return new DocSnap(this, this.db.docs.get(this.path)); }
  async set(data) { assertNoUndefined(data); this.db.docs.set(this.path, clone(data)); }
  async update(data) { await this.db._applyUpdate(this, data); }
}

class Query {
  constructor(db, collection, filters = [], max = Infinity) { this.db = db; this.collection = collection; this.filters = filters; this.max = max; }
  where(field, op, value) {
    if (op !== "==") throw new Error(`Operador no soportado en el fake: ${op}`);
    return new Query(this.db, this.collection, [...this.filters, [field, value]], this.max);
  }
  limit(n) { return new Query(this.db, this.collection, this.filters, n); }
  async get() {
    const docs = [];
    for (const [path, data] of this.db.docs) {
      const [col, id] = path.split("/");
      if (col !== this.collection) continue;
      if (this.filters.every(([f, v]) => data[f] === v)) docs.push(new DocSnap(new DocRef(this.db, col, id), data));
      if (docs.length >= this.max) break;
    }
    return { docs, size: docs.length, empty: docs.length === 0 };
  }
}

class FakeFirestore {
  constructor() { this.docs = new Map(); this._queue = Promise.resolve(); this.transactionCount = 0; }
  collection(name) {
    const db = this;
    const q = new Query(db, name);
    return { doc: (id = `auto-${Math.random().toString(36).slice(2, 10)}`) => new DocRef(db, name, id),
             where: (...a) => q.where(...a), limit: (n) => q.limit(n), get: () => q.get() };
  }
  seed(collection, id, data) { this.docs.set(`${collection}/${id}`, clone(data)); return this; }
  read(collection, id) { const d = this.docs.get(`${collection}/${id}`); return d === undefined ? undefined : clone(d); }
  snapshot() { return JSON.stringify([...this.docs.entries()].sort(([a], [b]) => a.localeCompare(b))); }
  async _applyUpdate(ref, data) {
    const current = this.docs.get(ref.path);
    if (current === undefined) throw new Error(`NOT_FOUND: ${ref.path}`);
    assertNoUndefined(data);
    this.docs.set(ref.path, { ...current, ...clone(data) });
  }
  runTransaction(fn) {
    const run = this._queue.then(async () => {
      this.transactionCount++;
      const writes = [];
      let wrote = false;
      const tx = {
        get: async (target) => {
          if (wrote) throw new Error("Firestore transactions require all reads to be executed before all writes.");
          return target.get();
        },
        set: (ref, data) => { wrote = true; writes.push(() => ref.set(data)); return tx; },
        create: (ref, data) => { wrote = true; writes.push(async () => {
          if (this.docs.has(ref.path)) throw new Error(`ALREADY_EXISTS: ${ref.path}`);
          await ref.set(data); }); return tx; },
        update: (ref, data) => { wrote = true; writes.push(() => ref.update(data)); return tx; },
        delete: (ref) => { wrote = true; writes.push(async () => { this.docs.delete(ref.path); }); return tx; },
      };
      const result = await fn(tx);
      for (const w of writes) await w();
      return result;
    });
    this._queue = run.catch(() => undefined);
    return run;
  }
}

/** Inyecta el fake como `lib/shared/firebase.js` ANTES de cargar los módulos reales. */
function installFakeDb() {
  const db = new FakeFirestore();
  const modPath = require.resolve("../../../lib/shared/firebase.js");
  require.cache[modPath] = { id: modPath, filename: modPath, loaded: true, exports: { db } };
  return db;
}

module.exports = { FakeFirestore, installFakeDb, Timestamp };
