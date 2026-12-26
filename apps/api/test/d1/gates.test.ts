/**
 * Stage A go/no-go checks against the LOCAL D1 emulator, using throwaway probe tables.
 * A local pass is not proof of hosted D1 behaviour.
 */
import type { D1Database, D1PreparedStatement } from '@cloudflare/workers-types';
import { afterAll, beforeEach, describe, expect, it } from 'vitest';
import { createLocalD1, type LocalD1 } from './harness';

let local: LocalD1;
let db: D1Database;

const q = (sql: string, ...args: unknown[]) => db.prepare(sql).bind(...args);
const count = async (table: string) =>
  (await q(`SELECT COUNT(*) AS n FROM ${table}`).first<{ n: number }>())!.n;
const stock = async (item: string) =>
  (await q('SELECT qty FROM p_balance WHERE item = ?', item).first<{ qty: number }>())?.qty;

interface Post {
  id: string;
  total?: number;
  qty?: number;
  item?: string;
  year?: number;
  key?: string;
}

/** The posting pattern of the design: unsealed, lines, posted, audit read-back. One batch. */
function posting({ id, total = 10000, qty = 1, item = 'tile', year = 2026, key = id }: Post) {
  return [
    q(
      `INSERT INTO p_doc (id, location_id, doc_year, doc_seq, total_paisa, idempotency_key)
       SELECT ?1, 'loc', ?2,
         (SELECT COALESCE(MAX(doc_seq), 0) + 1 FROM p_doc WHERE location_id = 'loc' AND doc_year = ?2),
         ?3, ?4`,
      id,
      year,
      total,
      key,
    ),
    q(`INSERT INTO p_line VALUES (?, ?, ?, ?, 10000)`, `${id}-1`, id, item, qty),
    q(`UPDATE p_doc SET status = 'posted' WHERE id = ?`, id),
    q(
      `INSERT INTO p_audit (entity_id, action)
       VALUES ((SELECT id FROM p_doc WHERE id = ? AND status = 'posted'), 'post')`,
      id,
    ),
  ];
}

const addStock = (item: string, qty: number) =>
  q('INSERT INTO p_movement (item, qty) VALUES (?, ?)', item, qty).run();

async function expectNothingPosted() {
  expect(await count('p_doc')).toBe(0);
  expect(await count('p_line')).toBe(0);
  expect(await count('p_audit')).toBe(0);
}

afterAll(async () => {
  await local?.dispose();
});

/** Each test gets an empty database. Triggers forbid deletes, so rebuild it instead. */
beforeEach(async () => {
  await local?.dispose();
  local = await createLocalD1();
  db = local.db;
  await q(`INSERT INTO p_location VALUES ('loc', 'JC')`).run();
  await addStock('tile', 10);
});

describe('G1 migrations', () => {
  it('applies from empty with multi-statement triggers, and a second run changes nothing', async () => {
    const triggers = await q(
      `SELECT COUNT(*) AS n FROM sqlite_master WHERE type = 'trigger'`,
    ).first<{ n: number }>();
    expect(triggers!.n).toBe(6);
    expect(local.migrate()).toMatch(/No migrations to apply/);
  });
});

describe('G2-G6 sealed posting and rollback', () => {
  it('G2 posts a complete document with its stock movement and audit row', async () => {
    await db.batch(posting({ id: 'd1' }));
    expect(await stock('tile')).toBe(9);
    expect(await count('p_audit')).toBe(1);
  });

  it('G3 a failure in the last statement undoes every earlier one and leaves no number gap', async () => {
    const failing = [...posting({ id: 'd1' }), q('INSERT INTO p_audit (entity_id) VALUES (NULL)')];
    await expect(db.batch(failing)).rejects.toThrow(/NOT NULL/);
    await expectNothingPosted();
    expect(await stock('tile')).toBe(10);
    await db.batch(posting({ id: 'd2' }));
    const row = await q('SELECT doc_seq FROM p_doc').first<{ doc_seq: number }>();
    expect(row!.doc_seq).toBe(1);
  });

  it('G4 a trigger abort during posting rolls back the whole batch', async () => {
    await expect(db.batch(posting({ id: 'd1', total: 20000 }))).rejects.toThrow(/total_mismatch/);
    await expectNothingPosted();
  });

  it('G5 negative stock, detected two triggers deep, rolls back the whole batch', async () => {
    await expect(db.batch(posting({ id: 'd1', qty: 11 }))).rejects.toThrow(/CHECK/);
    await expectNothingPosted();
    expect(await stock('tile')).toBe(10);
  });

  it('G5 two dispatches of the last stock: exactly one succeeds', async () => {
    const results = await Promise.allSettled([
      db.batch(posting({ id: 'd1', qty: 10 })),
      db.batch(posting({ id: 'd2', qty: 10 })),
    ]);
    expect(results.map((r) => r.status).sort()).toEqual(['fulfilled', 'rejected']);
    expect(await stock('tile')).toBe(0);
    expect(await count('p_doc')).toBe(1);
  });

  it('G6 a change that matches no row aborts the batch through the audit read-back', async () => {
    const batch = [
      q(`INSERT INTO p_alloc VALUES ('a', 'p', 't', 'active')`),
      q(`UPDATE p_doc SET status = 'posted' WHERE id = 'missing'`),
      q(
        `INSERT INTO p_audit (entity_id, action)
         VALUES ((SELECT id FROM p_doc WHERE id = 'missing' AND status = 'posted'), 'post')`,
      ),
    ];
    await expect(db.batch(batch)).rejects.toThrow(/NOT NULL/);
    expect(await count('p_alloc')).toBe(0);
  });
});

describe('G7 foreign keys and circles', () => {
  it('enforces references and refuses to delete a referenced row', async () => {
    await expect(q(`INSERT INTO p_return VALUES ('r', 'nope')`).run()).rejects.toThrow(/FOREIGN/);
    await q(`INSERT INTO p_sale (id) VALUES ('s')`).run();
    await q(`INSERT INTO p_return VALUES ('r', 's')`).run();
    await expect(q(`DELETE FROM p_sale WHERE id = 's'`).run()).rejects.toThrow(/FOREIGN/);
  });

  it('allows the circle and the self-reference to be filled in order', async () => {
    await db.batch([
      q(`INSERT INTO p_sale (id) VALUES ('s1')`),
      q(`INSERT INTO p_return VALUES ('r1', 's1')`),
      q(`INSERT INTO p_sale VALUES ('s2', 'r1', 's1')`),
    ]);
    expect(await count('p_sale')).toBe(2);
    await expect(q(`INSERT INTO p_sale VALUES ('s3', NULL, 's1')`).run()).rejects.toThrow(/UNIQUE/);
  });
});

describe('G8 numbering', () => {
  it('refuses a skipped or repeated number', async () => {
    const insert = (seq: number, id: string) =>
      q(
        `INSERT INTO p_doc (id, location_id, doc_year, doc_seq, total_paisa, idempotency_key)
         VALUES (?1, 'loc', 2026, ?2, 0, ?1)`,
        id,
        seq,
      ).run();
    await expect(insert(2, 'a')).rejects.toThrow(/number_out_of_order/);
    await insert(1, 'b');
    await expect(insert(1, 'c')).rejects.toThrow(/number_out_of_order|UNIQUE/);
  });

  it('stays consecutive under 25 simultaneous postings, some failing, and restarts by year', async () => {
    await addStock('tile', 100);
    const results = await Promise.allSettled(
      Array.from({ length: 25 }, (_, i) =>
        db.batch(posting({ id: `d${i}`, total: i % 5 === 0 ? 20000 : 10000 })),
      ),
    );
    expect(results.filter((r) => r.status === 'rejected')).toHaveLength(5);
    await db.batch(posting({ id: 'next-year', year: 2027 }));
    const rows = await q('SELECT doc_year, doc_seq FROM p_doc ORDER BY doc_year, doc_seq').all<{
      doc_year: number;
      doc_seq: number;
    }>();
    const seqs = (year: number) => rows.results.filter((r) => r.doc_year === year);
    expect(seqs(2026).map((r) => r.doc_seq)).toEqual(Array.from({ length: 20 }, (_, i) => i + 1));
    expect(seqs(2027).map((r) => r.doc_seq)).toEqual([1]);
  });
});

describe('G9-G11 protection and duplicates', () => {
  it('G9 a posted document cannot be edited, extended or deleted, but can be voided', async () => {
    await db.batch(posting({ id: 'd1' }));
    await expect(q(`UPDATE p_doc SET total_paisa = 0`).run()).rejects.toThrow(/frozen/);
    await expect(q(`INSERT INTO p_line VALUES ('x', 'd1', 'tile', 1, 1)`).run()).rejects.toThrow(
      /frozen/,
    );
    await expect(q('DELETE FROM p_doc').run()).rejects.toThrow(/delete_forbidden/);
    await q(`UPDATE p_doc SET status = 'void'`).run();
  });

  it('G10 allows only one active allocation per payment and target', async () => {
    await q(`INSERT INTO p_alloc VALUES ('a', 'p', 't', 'active')`).run();
    await expect(q(`INSERT INTO p_alloc VALUES ('b', 'p', 't', 'active')`).run()).rejects.toThrow(
      /UNIQUE/,
    );
    await q(`UPDATE p_alloc SET status = 'reversed'`).run();
    await q(`INSERT INTO p_alloc VALUES ('b', 'p', 't', 'active')`).run();
  });

  it('G11 a repeated submission creates one record and moves stock once', async () => {
    await db.batch(posting({ id: 'd1', key: 'form-1' }));
    await expect(db.batch(posting({ id: 'd2', key: 'form-1' }))).rejects.toThrow(/UNIQUE/);
    expect(await count('p_doc')).toBe(1);
    expect(await stock('tile')).toBe(9);
  });
});

describe('G12 money arithmetic', () => {
  it('rounds to whole rupees with half a rupee going up, in integers', async () => {
    const cast = async (paisa: number) =>
      (await q('SELECT ((CAST(?1 AS INTEGER) + 50) / 100) * 100 AS v', paisa).first<{
        v: number;
      }>())!.v;
    expect(await cast(10049)).toBe(10000);
    expect(await cast(10050)).toBe(10100);
  });

  // Finding: D1 binds a JavaScript number as SQL REAL, so "/" does not truncate.
  it('needs a CAST or an INTEGER column before doing arithmetic on a bound number', async () => {
    const type = await q('SELECT typeof(?1) AS t', 10049).first<{ t: string }>();
    expect(type!.t).toBe('real');
    const uncast = await q('SELECT ((?1 + 50) / 100) * 100 AS v', 10049).first<{ v: number }>();
    expect(uncast!.v).toBeCloseTo(10099);

    await q(
      `INSERT INTO p_doc (id, location_id, doc_year, doc_seq, total_paisa, idempotency_key)
       VALUES ('d2', 'loc', 2026, 1, ?1, 'd2')`,
      10000,
    ).run();
    const stored = await q(
      `SELECT typeof(total_paisa) AS t, ((total_paisa + 49 + 50) / 100) * 100 AS v
       FROM p_doc WHERE id = 'd2'`,
    ).first<{ t: string; v: number }>();
    expect(stored).toEqual({ t: 'integer', v: 10000 });
  });

  it('turns an integer overflow into an inexact number that a guard can detect', async () => {
    const big = await q('SELECT typeof(10000000000 * 1000000000) AS t').first<{ t: string }>();
    expect(big!.t).toBe('real');
    await expect(
      q(
        `INSERT INTO p_doc (id, location_id, doc_year, doc_seq, total_paisa, idempotency_key)
         VALUES ('o', 'loc', 2026, 1, 10000000000 * 1000000000, 'o')`,
      ).run(),
    ).rejects.toThrow(/CHECK/);
  });

  it('returns whole numbers exactly only up to 2^53 - 1', async () => {
    const safe = await q('SELECT 9007199254740991 AS v').first<{ v: number }>();
    expect(safe!.v).toBe(Number.MAX_SAFE_INTEGER);
    let unsafe: string;
    try {
      unsafe = String((await q('SELECT 9007199254740993 AS v').first<{ v: number }>())!.v);
    } catch (error) {
      unsafe = `error: ${(error as Error).message}`;
    }
    console.log(`G12 reading 9007199254740993 gave: ${unsafe}`);
  });
});

describe('G13 long documents', () => {
  const lines = JSON.stringify(Array.from({ length: 200 }, (_, i) => `l${i}`));

  it('inserts 200 lines with one statement from a JSON parameter and posts them', async () => {
    await addStock('tile', 500);
    const [header, , seal, audit] = posting({ id: 'd1', total: 200 * 10000 }) as [
      D1PreparedStatement,
      D1PreparedStatement,
      D1PreparedStatement,
      D1PreparedStatement,
    ];
    const insert = q(
      `INSERT INTO p_line (id, doc_id, item, qty, amount_paisa)
       SELECT value, 'd1', 'tile', 1, 10000 FROM json_each(?1)`,
      lines,
    );
    await db.batch([header, insert, seal, audit]);
    expect(await count('p_line')).toBe(200);
    expect(await stock('tile')).toBe(310);
  });

  it('records what the emulator enforces for parameter and statement limits', async () => {
    const params = Array.from({ length: 101 }, () => '?').join(',');
    const bound = await q(`SELECT ${params}`, ...Array.from({ length: 101 }, () => 1))
      .run()
      .then(() => 'accepted')
      .catch(() => 'refused');
    const many = await db
      .batch(Array.from({ length: 60 }, () => q('SELECT 1')))
      .then(() => 'accepted')
      .catch(() => 'refused');
    console.log(`G13 101 bound parameters: ${bound}; 60 statements in one batch: ${many}`);
  });
});
