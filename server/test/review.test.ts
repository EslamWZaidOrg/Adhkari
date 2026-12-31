import { describe, expect, it } from 'vitest';
import { call, signIn } from './helpers';

/** Neutral placeholders only: no religious text belongs in a test. */
const row = (id: string, more: Record<string, string> = {}) => ({
  'المعرّف': id,
  'الوقت': 'صباح',
  'النص': `نص تجريبي ${id}`,
  'الآيات': '',
  'التخريج': 'مصدر تجريبي',
  'نص الحديث في المصدر': 'كلام تجريبي كامل',
  'القرار': '',
  'اسم المراجع': '',
  'الحكم': '',
  'من حكم به': '',
  'بصمة (لا تغيّرها)': `hash-${id}`,
  ...more,
});
const columns = Object.keys(row('x'));

const upload = (c: Awaited<ReturnType<typeof signIn>>, ...rows: ReturnType<typeof row>[]) =>
  c.api('POST', 'review', { sheet: 'adhkar', columns, rows: rows.map((data, ord) => ({ ord, data, level: 'A', note: 'ملاحظة' })) });

/** As uploaded without triage notes, except the ids named. */
const uploadFlagged = (c: Awaited<ReturnType<typeof signIn>>, flagged: string[], ...rows: ReturnType<typeof row>[]) =>
  c.api('POST', 'review', { sheet: 'adhkar', columns, rows: rows.map((data, ord) => ({ ord, data, level: flagged.includes(data['المعرّف']) ? 'A' : '' })) });

const graded = { 'الحكم': 'تجريبي', 'من حكم به': 'تجريبي' };
const decide = (decision: string, version: number, input: Record<string, string> = graded) => ({
  sheet: 'adhkar',
  version,
  decision,
  input,
});

describe('content review', () => {
  it('is for signed-in admins only', async () => {
    expect((await call('/admin/api/review?sheet=adhkar')).status).toBe(401);
    expect((await call('/admin/api/review/a-1?sheet=adhkar')).status).toBe(401);
    expect((await call('/admin/api/review', { method: 'POST', body: {} })).status).toBe(401);
    expect((await call('/admin/api/review-export?sheet=adhkar')).status).toBe(401);
  });

  it('stores a sheet and gives it back with the decisions', async () => {
    const c = await signIn();
    await upload(c, row('a-1'), row('a-2'));
    const { rows } = await c.api('GET', 'review?sheet=adhkar');
    expect(rows.map((r: any) => [r.id, r.decision, r.level])).toEqual([['a-1', '', 'A'], ['a-2', '', 'A']]);

    await c.api('PUT', 'review/a-1?sheet=adhkar', decide('معتمد', 0));
    const out = await c.api('GET', 'review-export?sheet=adhkar&after=-1');
    expect(out.columns).toEqual(columns);
    expect(out.next).toBeNull();
    expect(out.rows[0]).toMatchObject({ decision: 'معتمد', reviewer: 'owner', input: graded });
    expect(out.rows[1]).toMatchObject({ decision: '', input: {} });
  });

  it('refuses what the importer would refuse', async () => {
    const c = await signIn();
    await upload(c, row('a-1'), row('a-2', { 'الآيات': 'سورة 1' }));
    const put = (id: string, body: unknown, status: number) => c.api('PUT', `review/${id}?sheet=adhkar`, body, status);
    expect((await put('a-1', decide('معتمد', 0, {}), 422)).error).toBe('review_no_grade');
    expect((await put('a-1', decide('موافق', 0), 422)).error).toBe('bad_decision');
    expect((await put('a-1', decide('', 0, { 'النص': 'x' }), 422)).error).toBe('bad_row');
    expect((await put('a-1', decide('', 0, { 'تصحيح العدد': '0' }), 422)).error).toBe('review_bad_number');
    expect((await put('a-1', decide('', 0, { 'تصحيح الفضل المقتطع': 'ليس منه' }), 422)).error).toBe('review_quote');
    expect((await put('a-2', decide('', 0, { 'تصحيح النص': 'x' }), 422)).error).toBe('review_quran');
    // Verses need no grade.
    await put('a-2', decide('معتمد', 0, {}), 200);
  });

  it('approves all that can be approved, and leaves the rest', async () => {
    const c = await signIn();
    await uploadFlagged(c, ['a-5'], row('a-1', graded), row('a-2'), row('a-3', { 'الآيات': 'سورة 1' }), row('a-4', graded), row('a-5', graded));
    await c.api('PUT', 'review/a-4?sheet=adhkar', decide('مرفوض', 0));
    expect(await c.api('POST', 'review-approve-all', { sheet: 'adhkar' })).toMatchObject({ approved: 2, flagged: 1, skipped: 1 });
    const { rows } = await c.api('GET', 'review?sheet=adhkar');
    expect(rows.map((r: any) => r.decision)).toEqual(['معتمد', '', 'معتمد', 'مرفوض', '']);
    expect((await call('/admin/api/review-approve-all', { method: 'POST', body: {} })).status).toBe(401);
  });

  it('does not let one reviewer write over another', async () => {
    const c = await signIn();
    await upload(c, row('a-1'));
    await c.api('PUT', 'review/a-1?sheet=adhkar', decide('مرفوض', 0));
    expect((await c.api('PUT', 'review/a-1?sheet=adhkar', decide('معتمد', 0), 409)).error).toBe('review_changed');
  });

  it('keeps a decision on a new upload only while the content is the same', async () => {
    const c = await signIn();
    await upload(c, row('a-1'), row('a-2'));
    await c.api('PUT', 'review/a-1?sheet=adhkar', decide('معتمد', 0));
    await c.api('PUT', 'review/a-2?sheet=adhkar', decide('معتمد', 0));
    await upload(c, row('a-1'), row('a-2', { 'بصمة (لا تغيّرها)': 'changed' }));
    const { rows } = await c.api('GET', 'review?sheet=adhkar');
    expect(rows.map((r: any) => r.decision)).toEqual(['معتمد', '']);
    const { row: changed } = await c.api('GET', 'review/a-2?sheet=adhkar');
    expect(changed.input).toEqual({});
  });
});
