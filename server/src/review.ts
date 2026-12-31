/**
 * The content review section. It keeps the rows of the review sheets and what the reviewer decided,
 * and gives them back in the same columns. tool/import_review.dart stays the only way into the app
 * and checks everything again; the rules below only tell the reviewer early.
 */
import type { Admin, Env } from './env';
import { HttpError, json, now, readJson } from './http';

type Sheet = 'adhkar' | 'translation';
type Cells = Record<string, string>;

export const DECISIONS = ['معتمد', 'مرفوض', 'يحتاج تعديل'];

/** The columns a reviewer may fill in, as tool/src/review.dart and translation.dart name them. */
export const EDITABLE: Record<Sheet, string[]> = {
  adhkar: [
    'الحكم',
    'من حكم به',
    'الأولوية',
    'ملاحظات المراجع',
    'تصحيح الوقت',
    'تصحيح الموقف',
    'تصحيح ما قبل النص',
    'تصحيح النص',
    'تصحيح العدد',
    'تصحيح الفضل',
    'تصحيح الفضل المقتطع',
    'تصحيح التخريج',
    'تصحيح المعاني',
  ],
  translation: [
    'ملاحظات المراجع',
    'تصحيح الترجمة',
    'تصحيح النطق بحروف إنجليزية',
    'تصحيح الفضل بالإنجليزية',
    'تصحيح التخريج بالإنجليزية',
    'تصحيح المعاني بالإنجليزية',
  ],
};

const MAX_CHUNK = 512 * 1024;
const MAX_CELL = 20000;
const PAGE = 100;

const sheetOf = (value: unknown): Sheet => {
  if (value !== 'adhkar' && value !== 'translation') throw new HttpError(422, 'bad_sheet');
  return value;
};

const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);

function cells(value: unknown): Cells {
  if (!isRecord(value)) throw new HttpError(422, 'bad_row');
  for (const cell of Object.values(value)) {
    if (typeof cell !== 'string' || cell.length > MAX_CELL) throw new HttpError(422, 'bad_row');
  }
  return value as Cells;
}

/**
 * Stores a part of a sheet. A row whose fingerprint did not change keeps its decision; a changed
 * one loses it, because what was decided is no longer what is shown.
 */
export async function upload(env: Env, request: Request, admin: Admin) {
  const body = await readJson(request, MAX_CHUNK);
  const sheet = sheetOf(body.sheet);
  const columns = body.columns;
  if (!Array.isArray(columns) || !columns.every((c) => typeof c === 'string') || !columns.includes('المعرّف')) {
    throw new HttpError(422, 'bad_sheet');
  }
  if (!Array.isArray(body.rows) || body.rows.length > 200) throw new HttpError(422, 'bad_row');
  const statement = env.DB.prepare(
    `INSERT INTO review_rows (sheet, id, ord, data, hash, level, note, decision, reviewer, updated_at, updated_by)
     VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11)
     ON CONFLICT (sheet, id) DO UPDATE SET
       ord = ?3, data = ?4,
       level = CASE WHEN ?6 = '' AND hash = ?5 THEN level ELSE ?6 END,
       note = CASE WHEN ?7 = '' AND hash = ?5 THEN note ELSE ?7 END,
       decision = CASE WHEN hash <> ?5 THEN ?8 WHEN decision = '' THEN ?8 ELSE decision END,
       reviewer = CASE WHEN hash <> ?5 THEN ?9 WHEN decision = '' THEN ?9 ELSE reviewer END,
       input = CASE WHEN hash <> ?5 THEN '{}' ELSE input END,
       version = version + 1,
       hash = ?5`,
  );
  const time = now();
  const batch = body.rows.map((row: unknown) => {
    if (!isRecord(row)) throw new HttpError(422, 'bad_row');
    const data = cells(row.data);
    const id = data['المعرّف']?.trim() ?? '';
    if (!/^[A-Za-z0-9-]{1,64}$/.test(id) || !Number.isInteger(row.ord)) throw new HttpError(422, 'bad_row');
    const level = row.level === 'A' || row.level === 'B' ? row.level : '';
    const note = typeof row.note === 'string' ? row.note.slice(0, 4000) : '';
    // A sheet that was partly filled in a spreadsheet brings its decisions with it.
    const given = DECISIONS.includes(data['القرار']?.trim()) ? data['القرار'].trim() : '';
    const reviewer = given ? (data['اسم المراجع'] ?? '').trim() : '';
    return statement.bind(
      sheet, id, row.ord, JSON.stringify(data), data['بصمة (لا تغيّرها)'] ?? '', level, note, given, reviewer,
      given ? time : null, given ? admin.username : '',
    );
  });
  batch.push(
    env.DB.prepare('INSERT OR REPLACE INTO meta (k, v) VALUES (?, ?)').bind(`review_columns_${sheet}`, JSON.stringify(columns)),
  );
  await env.DB.batch(batch);
  return json({ saved: body.rows.length });
}

/** Every row of a sheet, in short: enough to filter, search and count. */
export async function list(env: Env, url: URL) {
  const sheet = sheetOf(url.searchParams.get('sheet'));
  const { results } = await env.DB.prepare(
    `SELECT id, ord, level, decision,
       json_extract(data, '$."النص"') AS text,
       json_extract(data, '$."النص العربي"') AS arabic,
       json_extract(data, '$."الوقت"') AS category
     FROM review_rows WHERE sheet = ? ORDER BY ord`,
  )
    .bind(sheet)
    .all<{ id: string; ord: number; level: string; decision: string; text: string | null; arabic: string | null; category: string | null }>();
  return json({
    rows: results.map(({ arabic, text, category, ...r }) => ({ ...r, text: text ?? arabic ?? '', category: category ?? '' })),
  });
}

interface Row {
  id: string;
  ord: number;
  data: string;
  level: string;
  note: string;
  decision: string;
  reviewer: string;
  input: string;
  version: number;
  updated_at: string | null;
}

const find = (env: Env, sheet: Sheet, id: string) =>
  env.DB.prepare('SELECT * FROM review_rows WHERE sheet = ? AND id = ?').bind(sheet, id).first<Row>();

const view = (r: Row) => ({
  id: r.id,
  data: JSON.parse(r.data) as Cells,
  level: r.level,
  note: r.note,
  decision: r.decision,
  reviewer: r.reviewer,
  input: JSON.parse(r.input) as Cells,
  version: r.version,
  updatedAt: r.updated_at,
});

export async function get(env: Env, url: URL, id: string) {
  const row = await find(env, sheetOf(url.searchParams.get('sheet')), id);
  if (!row) throw new HttpError(404, 'not_found');
  return json({ row: view(row) });
}

/** What the importer would refuse for an approval, told before it happens. */
function missing(sheet: Sheet, data: Cells, input: Cells): string | null {
  const value = (column: string, fix?: string) => {
    const changed = fix ? (input[fix] ?? '').trim() : '';
    if (changed) return changed === 'احذف' ? '' : changed;
    return (input[column] ?? data[column] ?? '').trim();
  };
  if (sheet !== 'adhkar') return null;
  if (!value('التخريج', 'تصحيح التخريج')) return 'review_no_source';
  if (!value('الآيات') && (!value('الحكم') || !value('من حكم به'))) return 'review_no_grade';
  return null;
}

export async function decide(env: Env, request: Request, admin: Admin, id: string) {
  const body = await readJson(request);
  const sheet = sheetOf(body.sheet);
  const row = await find(env, sheet, id);
  if (!row) throw new HttpError(404, 'not_found');
  if (body.version !== row.version) throw new HttpError(409, 'review_changed');
  const decision = body.decision;
  if (decision !== '' && !DECISIONS.includes(decision as string)) throw new HttpError(422, 'bad_decision');
  // Who is signed in is who reviewed.
  const reviewer = admin.username;
  const data = JSON.parse(row.data) as Cells;
  const input = cells(body.input ?? {});
  if (Object.keys(input).some((k) => !EDITABLE[sheet].includes(k))) throw new HttpError(422, 'bad_row');
  if (sheet === 'adhkar') {
    if ((input['تصحيح النص'] ?? '').trim() && data['الآيات']?.trim()) throw new HttpError(422, 'review_quran');
    const repeat = (input['تصحيح العدد'] ?? '').trim();
    if (repeat && !/^[1-9١-٩][0-9٠-٩]*$/.test(repeat)) throw new HttpError(422, 'review_bad_number');
    const priority = (input['الأولوية'] ?? '').trim();
    if (priority && !/^[1-9١-٩][0-9٠-٩]*$/.test(priority)) throw new HttpError(422, 'review_bad_number');
    const quote = (input['تصحيح الفضل المقتطع'] ?? '').trim();
    if (quote && quote !== 'احذف' && !(data['نص الحديث في المصدر'] ?? '').includes(quote)) {
      throw new HttpError(422, 'review_quote');
    }
  }
  if (decision === 'معتمد') {
    const problem = missing(sheet, data, input);
    if (problem) throw new HttpError(422, problem);
  }
  const done = await env.DB.prepare(
    `UPDATE review_rows SET decision = ?, reviewer = ?, input = ?, version = version + 1, updated_at = ?, updated_by = ?
     WHERE sheet = ? AND id = ? AND version = ? RETURNING *`,
  )
    .bind(decision, decision ? reviewer : '', JSON.stringify(input), now(), admin.username, sheet, id, row.version)
    .first<Row>();
  if (!done) throw new HttpError(409, 'review_changed');
  return json({ row: view(done) });
}

/**
 * Approves every undecided row of a sheet for the signed-in admin. Rows already decided stay as they
 * are. A row triage marked as needing a close look (level A) is left to be opened one by one, and so
 * is a row the importer would refuse (no source, or no grade). Both are counted.
 */
export async function approveAll(env: Env, request: Request, admin: Admin) {
  const sheet = sheetOf((await readJson(request)).sheet);
  const { results } = await env.DB.prepare("SELECT * FROM review_rows WHERE sheet = ? AND decision = ''").bind(sheet).all<Row>();
  const open = results.filter((r) => r.level !== 'A');
  const ready = open.filter((r) => !missing(sheet, JSON.parse(r.data) as Cells, JSON.parse(r.input) as Cells));
  const statement = env.DB.prepare(
    `UPDATE review_rows SET decision = 'معتمد', reviewer = ?1, version = version + 1, updated_at = ?2, updated_by = ?1
     WHERE sheet = ?3 AND id = ?4 AND version = ?5`,
  );
  const time = now();
  let approved = 0;
  for (let i = 0; i < ready.length; i += 100) {
    const done = await env.DB.batch(ready.slice(i, i + 100).map((r) => statement.bind(admin.username, time, sheet, r.id, r.version)));
    approved += done.reduce((n, d) => n + d.meta.changes, 0);
  }
  return json({ approved, flagged: results.length - open.length, skipped: open.length - ready.length });
}

/** The sheet in parts, for the browser to write as the CSV that goes back to the project. */
export async function download(env: Env, url: URL) {
  const sheet = sheetOf(url.searchParams.get('sheet'));
  const after = Number(url.searchParams.get('after') ?? -1);
  if (!Number.isInteger(after)) throw new HttpError(422, 'bad_row');
  const columns = await env.DB.prepare('SELECT v FROM meta WHERE k = ?').bind(`review_columns_${sheet}`).first<string>('v');
  if (!columns) throw new HttpError(404, 'not_found');
  const { results } = await env.DB.prepare('SELECT * FROM review_rows WHERE sheet = ? AND ord > ? ORDER BY ord LIMIT ?')
    .bind(sheet, after, PAGE)
    .all<Row>();
  return json({
    columns: JSON.parse(columns),
    rows: results.map((r) => ({ data: JSON.parse(r.data), input: JSON.parse(r.input), decision: r.decision, reviewer: r.reviewer })),
    next: results.length === PAGE ? results[results.length - 1].ord : null,
  });
}
