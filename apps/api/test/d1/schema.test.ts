/**
 * Stage B schema checks against the LOCAL D1 emulator, using the real migrations.
 * Only migrations 0001 to 0008 are applied: tables, constraints and indexes without triggers.
 */
import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import type { D1Database } from '@cloudflare/workers-types';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { columnsOf, fresh, id, insert, loadFixture, type Row } from './fixture';
import { createLocalD1, type LocalD1 } from './harness';

const root = join(dirname(fileURLToPath(import.meta.url)), '../../../..');
const migrationDir = join(root, 'migrations');
const migrations = readdirSync(migrationDir)
  .filter((f) => f.endsWith('.sql') && Number(f.slice(0, 4)) <= 8)
  .sort()
  .map((file) => ({ file, sql: readFileSync(join(migrationDir, file), 'utf8') }));
const allSql = migrations.map((m) => m.sql).join('\n');
const checkNames = [...allSql.matchAll(/CONSTRAINT (ck_\w+)/g)].map((m) => m[1]!);
const uniqueIndexes = [
  ...allSql.matchAll(/CREATE UNIQUE INDEX (\w+) ON (\w+) \((.+?)\)(?: WHERE (.+?))?;/g),
].map((m) => ({ name: m[1]!, table: m[2]!, cols: m[3]!, where: m[4] }));
const listIndexes = [...allSql.matchAll(/CREATE INDEX (\w+) ON (\w+) \((.+?)\);/g)].map((m) => ({
  name: m[1]!,
  table: m[2]!,
  cols: m[3]!.split(', '),
}));

/** The approved design, read from the document itself. */
function documentedTables() {
  const doc = readFileSync(join(root, 'docs/phase-1/tables.md'), 'utf8');
  return doc
    .split(/^### `/m)
    .slice(1)
    .map((section) => {
      const name = section.slice(0, section.indexOf('`'));
      const columns = section
        .split(/^## /m)[0]!
        .split('\n')
        .map((l) => /^\| `(\w+)`\s+\| (\w+)\s+\|(.*)\|\s*$/.exec(l))
        .filter((m) => m !== null)
        .map((m) => ({
          name: m[1]!,
          type: m[2]!,
          optional: /(^|; )optional$/.test(m[3]!.trim()),
          references: /references `(\w+)`/.exec(m[3]!)?.[1],
        }));
      return { name, columns };
    })
    .filter((t) => t.columns.length > 0);
}
const documented = documentedTables();

let local: LocalD1;
let db: D1Database;
const all = async <T = Row>(sql: string, ...args: unknown[]) =>
  (
    await db
      .prepare(sql)
      .bind(...args)
      .all<T>()
  ).results;
const run = (sql: string, ...args: unknown[]) =>
  db
    .prepare(sql)
    .bind(...args)
    .run();

interface ForeignKey {
  table: string;
  from: string;
  to: string;
  on_delete: string;
}
const foreignKeys: (ForeignKey & { child: string })[] = [];

beforeAll(async () => {
  local = await createLocalD1('schema/wrangler.toml', 8);
  db = local.db;
  await loadFixture(db);
  for (const t of documented) {
    for (const fk of await all<ForeignKey>(`PRAGMA foreign_key_list(${t.name})`)) {
      foreignKeys.push({ ...fk, child: t.name });
    }
  }
});

afterAll(async () => {
  await local?.dispose();
});

describe('tables and columns match docs/phase-1/tables.md', () => {
  it('has exactly the 61 documented tables, all STRICT', async () => {
    const tables = await all<{ name: string; sql: string }>(
      `SELECT name, sql FROM sqlite_master WHERE type = 'table'
       AND name NOT LIKE 'sqlite_%' AND name NOT LIKE '\\_cf%' ESCAPE '\\' AND name <> 'd1_migrations'`,
    );
    expect(tables.map((t) => t.name).sort()).toEqual(documented.map((t) => t.name).sort());
    expect(tables).toHaveLength(61);
    expect(tables.filter((t) => !t.sql.endsWith('STRICT'))).toEqual([]);
  });

  it('has the documented columns, in order, with the documented type and optionality', async () => {
    const sqlType = (t: string) => (t === 'INT' || t === 'BOOL' ? 'INTEGER' : 'TEXT');
    for (const table of documented) {
      const actual = (await columnsOf(db, table.name)).map((c) => ({
        name: c.name,
        type: c.type,
        optional: !c.notnull && !(c.pk && c.type === 'INTEGER'),
      }));
      const expected = table.columns.map((c) => ({
        name: c.name,
        type: sqlType(c.type),
        optional: c.optional,
      }));
      expect({ table: table.name, columns: actual }).toEqual({
        table: table.name,
        columns: expected,
      });
    }
  });

  it('has exactly the 241 documented foreign keys, all refusing deletion', () => {
    const expected = documented.flatMap((t) =>
      t.columns.filter((c) => c.references).map((c) => `${t.name}.${c.name}>${c.references}`),
    );
    const actual = foreignKeys.map((f) => `${f.child}.${f.from}>${f.table}`);
    expect(actual.sort()).toEqual(expected.sort());
    expect(actual).toHaveLength(241);
    expect(foreignKeys.filter((f) => f.on_delete !== 'RESTRICT')).toEqual([]);
  });

  it('never refers to a table from a later migration', () => {
    const created = new Set<string>();
    for (const { file, sql } of migrations) {
      for (const m of sql.matchAll(/CREATE TABLE (\w+)/g)) created.add(m[1]!);
      const later = [...sql.matchAll(/REFERENCES (\w+)/g)].filter((m) => !created.has(m[1]!));
      expect({ file, later: later.map((m) => m[1]) }).toEqual({ file, later: [] });
    }
  });

  it('applies once: a second run changes nothing', () => {
    expect(local.migrate()).toMatch(/No migrations to apply/);
  });
});

describe('every foreign key is enforced', () => {
  it('holds valid data in all 61 tables', async () => {
    for (const t of documented) {
      const rows = await all(`SELECT 1 AS n FROM ${t.name} LIMIT 1`);
      expect({ table: t.name, rows: rows.length }).toEqual({ table: t.name, rows: 1 });
    }
    expect(await all('PRAGMA foreign_key_check')).toEqual([]);
  });

  it('refuses a missing target on all 241 columns', async () => {
    const failures: string[] = [];
    for (const fk of foreignKeys) {
      const where = `rowid = (SELECT rowid FROM ${fk.child} WHERE ${fk.from} IS NOT NULL LIMIT 1)`;
      const result = await run(
        `UPDATE ${fk.child} SET ${fk.from} = ? WHERE ${where}`,
        id('missing'),
      )
        .then((r) => `accepted (${r.meta.changes} rows)`)
        .catch((e: Error) => e.message);
      if (!/FOREIGN KEY/.test(result)) failures.push(`${fk.child}.${fk.from}: ${result}`);
    }
    expect(failures).toEqual([]);
  });

  it('refuses to delete a referenced row, for all 241 columns', async () => {
    const failures: string[] = [];
    for (const fk of foreignKeys) {
      const result = await run(
        `DELETE FROM ${fk.table} WHERE ${fk.to} =
         (SELECT ${fk.from} FROM ${fk.child} WHERE ${fk.from} IS NOT NULL LIMIT 1)`,
      )
        .then((r) => `accepted (${r.meta.changes} rows)`)
        .catch((e: Error) => e.message);
      if (!/FOREIGN KEY/.test(result)) failures.push(`${fk.child}.${fk.from}: ${result}`);
    }
    expect(failures).toEqual([]);
  });
});

/** SQL that breaks one rule, starting from the valid fixture rows. */
const ZERO = `'${id('missing')}'`;
const BROKEN: Record<string, [set: string, where?: string]> = {
  number_complete: ['doc_year = NULL', 'doc_no IS NOT NULL'],
  number_format: [`doc_no = 'wrong'`, 'doc_no IS NOT NULL'],
  number_positive: [
    `doc_seq = 0, doc_no = substr(doc_no, 1, length(doc_no) - 6) || '000000'`,
    'doc_no IS NOT NULL',
  ],
  voided_by_when_void: ['voided_by = NULL', `status = 'void'`],
  voided_at_when_void: ['voided_at = NULL', `status = 'void'`],
  void_reason_when_void: [`void_reason = 'no'`, `status = 'void'`],
  cheque_state_only_cheque: [
    `cheque_state = 'pending'`,
    `method = 'cash' OR method = 'bank_transfer'`,
  ],
  cheque_date_only_cheque: [
    `cheque_state_date = '2026-01-20'`,
    `method = 'cash' OR method = 'bank_transfer'`,
  ],
  staff_has_no_owner_fields: [`pin_hash = 'x'`, `account_type = 'staff'`],
  value_is_json: [`value_json = '{'`],
  explanation_to_close: [`status = 'closed'`],
  discount_range: ['discount_bps = 10001'],
  cancel_reason_when_cancelled: [`status = 'cancelled'`],
  delivery_has_number: [`sale_type = 'opening_balance'`],
  total_identity: ['total_paisa = total_paisa + 100'],
  adjustment_only_on_replacement: ['return_adjustment_paisa = 100', 'replaces_id IS NULL'],
  delivery_confirmation_complete: [
    'delivered_confirmed_by = NULL',
    'delivered_confirmed_at IS NOT NULL',
  ],
  gross_half_up: ['gross_paisa = 100, net_paisa = 100'],
  net_identity: ['net_paisa = net_paisa + 100'],
  opening_has_no_number: ['doc_year = NULL, doc_seq = NULL, doc_no = NULL', 'doc_no IS NOT NULL'],
  cash_account_by_method: ['cash_account_id = NULL', `method = 'cash'`],
  return_by_method: ['sale_return_id = NULL', `method = 'return_credit'`],
  unallocated_range: ['unallocated_paisa = amount_paisa + 1'],
  cash_account_required: ['cash_account_id = NULL', `method = 'bank_transfer'`],
  columns_for_kind: ['unit_id = NULL', `line_kind = 'material'`],
  reason_when_not_active: [`status = 'closed', reversal_reason = NULL`],
  replacement_has_no_value: [`kind = 'replacement', amount_paisa = 100`, `kind = 'return'`],
  line_only_for_price_reduction: ['purchase_item_id = NULL', `kind = 'price_reduction'`],
  note_needs_purchase: ['purchase_id = NULL', 'supplier_credit_note_id IS NOT NULL'],
  waste_within_actual: ['wasted_qty_milli = actual_qty_milli + 1'],
  approval_to_post: ['approval_id = NULL'],
  delta_not_zero: ['delta_qty_milli = 0'],
  accounts_differ: ['to_account_id = from_account_id'],
  cash_account_by_type: ['cash_account_id = NULL', `entry_type = 'given'`],
  expense_only_for_deduction: [`expense_id = ${ZERO}`, `entry_type = 'given'`],
  cash_account_unless_opening_loan: ['cash_account_id = NULL'],
  loan_for_loan_types: ['loan_id = NULL'],
  exactly_one_source: ['CUSTOM'],
  source_matches_type: [`movement_type = 'sale_issue'`, `movement_type = 'purchase_receipt'`],
  quantity_not_zero: ['quantity_milli = 0'],
  quantity_sign: ['quantity_milli = -quantity_milli', `movement_type = 'purchase_receipt'`],
  reversal_has_original: ['reverses_movement_id = NULL', `movement_type = 'reversal'`],
  amount_not_zero: ['amount_paisa = 0'],
};

/** Single-column rules are named ck_<table>__<column>_<kind>. */
function violation(table: string, rule: string): [set: string, where?: string] {
  if (rule in BROKEN) return BROKEN[rule]!;
  if (rule === 'id_length') return [`id = 'short'`];
  const m = /^(\w+?)_(bool|date|ts|enum|range|positive|not_negative|whole_rupees)$/.exec(rule);
  if (!m) throw new Error(`No violation written for ${table} ${rule}`);
  const [, column, kind] = m as unknown as [string, string, string];
  const value = {
    bool: '2',
    date: `'2026-02-30'`,
    ts: `'not a time'`,
    enum: `'unknown'`,
    range: '9007199254740992',
    positive: '0',
    not_negative: '-1',
    whole_rupees: `${column} + 1`,
  }[kind]!;
  return [`${column} = ${value}`];
}

describe('every CHECK constraint refuses bad data', () => {
  it.each(checkNames)('%s', async (name) => {
    const [table, rule] = name.slice(3).split('__') as [string, string];
    let [set, where] = violation(table, rule);
    if (set === 'CUSTOM') {
      set =
        table === 'stock_movements'
          ? `sale_item_id = '${id('si1')}'`
          : `money_entry_id = '${id('me')}'`;
      where =
        table === 'stock_movements'
          ? `movement_type = 'reversal'`
          : 'customer_payment_id IS NOT NULL';
    }
    const target = `SELECT rowid FROM ${table} ${where ? `WHERE ${where}` : ''} LIMIT 1`;
    expect(await all(target), 'a fixture row to break').toHaveLength(1);
    await expect(run(`UPDATE ${table} SET ${set} WHERE rowid = (${target})`)).rejects.toThrow(
      new RegExp(`CHECK constraint failed: ${name}\\b`),
    );
  });
});

/** Columns that must differ on a copied row so that only the rule under test is broken. */
const FRESHEN = ['id', 'idempotency_key', 'code', 'username', 'token_hash', 'setting_key'];

describe('every unique index refuses a duplicate', () => {
  it.each(uniqueIndexes)('$name', async ({ name, table, cols, where }) => {
    const [row] = await all<Row>(`SELECT * FROM ${table} WHERE ${where ?? '1'} LIMIT 1`).then(
      async (found) => {
        const keys = cols.split(', ').filter((c) => !c.startsWith('('));
        const filled = await all<Row>(
          `SELECT * FROM ${table} WHERE ${where ?? '1'} AND ${keys.map((k) => `${k} IS NOT NULL`).join(' AND ')} LIMIT 1`,
        );
        return filled.length ? filled : found;
      },
    );
    expect(row, 'a fixture row to copy').toBeDefined();
    const copy: Row = { ...row };
    const kept = cols.split(', ');
    for (const column of FRESHEN) {
      if (column in copy && !kept.includes(column)) {
        copy[column] = column === 'id' ? id(`dup${fresh()}`) : `dup${fresh()}`;
      }
    }
    if ('seq' in copy) delete copy.seq;
    if (typeof copy.doc_no === 'string') {
      // A document number contains its year and sequence, so vary the other part.
      if (kept.includes('doc_no')) copy.location_id = id('HO');
      else if (kept.includes('doc_seq')) copy.doc_no = `ZZ-${copy.doc_no}`;
      else {
        copy.doc_seq = 500 + fresh();
        copy.doc_no = copy.doc_no.replace(/\d{6}$/, String(copy.doc_seq).padStart(6, '0'));
      }
    }
    if ('line_no' in copy && !kept.includes('line_no')) copy.line_no = 500 + fresh();
    if (table === 'stock_balances') {
      if (kept.includes('last_movement_id')) copy.item_id = id('spare');
      else copy.last_movement_id = id('m1');
    }
    if (table === 'stock_balances' && kept.includes('last_movement_id')) {
      await db.batch([
        insert(db, 'items', {
          id: id('spare'),
          item_type: 'product',
          code: 'P-spare',
          name: 'Spare',
          base_unit_id: id('u'),
          is_active: 1,
        }),
      ]);
    }
    if (table === 'accounts' && kept.includes('username')) copy.account_type = row!.account_type!;
    const expected = cols.includes('(') ? name : `${table}.${kept[0]}`;
    await expect(insert(db, table, copy).run()).rejects.toThrow(
      new RegExp(`UNIQUE constraint failed: .*(${expected}|${name})`),
    );
  });
});

describe('indexes', () => {
  it('every non-attribution foreign key is the first column of an index', async () => {
    const attribution =
      /^(created_by|voided_by|cancelled_by|reversed_by|acknowledged_by|delivered_confirmed_by|closed_by|updated_by|requested_by|session_id|void_approval_id)$/;
    const missing: string[] = [];
    for (const fk of foreignKeys) {
      if (attribution.test(fk.from) && /^(employees|sessions|pin_approvals)$/.test(fk.table))
        continue;
      const indexes = await all<{ name: string }>(`PRAGMA index_list(${fk.child})`);
      let covered = false;
      for (const index of indexes) {
        const first = await all<{ name: string }>(`PRAGMA index_info(${index.name})`);
        covered ||= first[0]?.name === fk.from;
      }
      if (!covered) missing.push(`${fk.child}.${fk.from}`);
    }
    expect(missing).toEqual([]);
  });

  it('list queries use an index', async () => {
    const unused: string[] = [];
    for (const { name, table, cols } of listIndexes) {
      const where = cols
        .map((c, i) => `${c} ${i === cols.length - 1 ? '>=' : '='} 'x'`)
        .join(' AND ');
      const plan = await all<{ detail: string }>(
        `EXPLAIN QUERY PLAN SELECT * FROM ${table} WHERE ${where}`,
      );
      if (!plan.some((p) => /USING (COVERING )?INDEX/.test(p.detail))) unused.push(name);
    }
    expect(unused).toEqual([]);
  });
});
