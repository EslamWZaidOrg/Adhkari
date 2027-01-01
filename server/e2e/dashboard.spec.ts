import { expect, test, type Page } from '@playwright/test';
import { mkdirSync, readFileSync } from 'node:fs';
import { deflateSync } from 'node:zlib';

const SHOTS = process.env.SHOTS;
const PASSWORD = 'a long test password';

/** Every page must log no errors and break no CSP rule, and never scroll sideways. */
let errors: string[] = [];
test.beforeEach(({ page }) => {
  errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => {
    // The browser logs the refusals the tests provoke on purpose.
    if (m.type() === 'error' && !/status of (401|403|409|422)/.test(m.text())) errors.push(m.text());
  });
});
test.afterEach(() => expect(errors).toEqual([]));

async function look(page: Page, name: string, full = true) {
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
  expect(overflow, `sideways scroll on ${name}`).toBeLessThanOrEqual(0);
  if (!SHOTS) return;
  mkdirSync(SHOTS, { recursive: true });
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: `${SHOTS}/${test.info().project.name}-${name}.png`, fullPage: full });
}

async function signIn(page: Page) {
  await page.goto('/');
  await page.getByLabel('اسم المستخدم').fill('owner');
  await page.getByLabel('كلمة السر').fill(PASSWORD);
  await page.getByRole('button', { name: 'دخول' }).click();
  await expect(page.getByRole('heading', { name: 'الرئيسية' })).toBeVisible();
}

const nav = (page: Page, name: string) => page.locator('nav.dock').getByRole('link', { name }).click();

/** A real PNG, made here so that no picture is kept in the repository. */
function png(width: number, height: number, noisy = false): Buffer {
  const table = Array.from({ length: 256 }, (_, n) => {
    for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
    return n >>> 0;
  });
  const chunk = (type: string, data: Buffer) => {
    const out = Buffer.alloc(12 + data.length);
    out.writeUInt32BE(data.length, 0);
    out.write(type, 4);
    data.copy(out, 8);
    const crc = out.subarray(4, 8 + data.length).reduce((c, x) => table[(c ^ x) & 255] ^ (c >>> 8), 0xffffffff);
    out.writeUInt32BE((crc ^ 0xffffffff) >>> 0, 8 + data.length);
    return out;
  };
  const rows = Buffer.alloc(height * (width * 3 + 1));
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const noise = noisy ? ((x * 7919 + y * 104729 + x * y) % 97) : 0;
      rows.set([40 + (x * 150) / width + noise, 60 + (y * 120) / height + ((noise * 3) % 89), 100 + ((noise * 7) % 83)], y * (width * 3 + 1) + 1 + x * 3);
    }
  }
  const head = Buffer.alloc(13);
  head.writeUInt32BE(width, 0);
  head.writeUInt32BE(height, 4);
  head.set([8, 2, 0, 0, 0], 8);
  return Buffer.concat([Buffer.from('\x89PNG\r\n\x1a\n', 'binary'), chunk('IHDR', head), chunk('IDAT', deflateSync(rows)), chunk('IEND', Buffer.alloc(0))]);
}

const api = async (page: Page, path: string) => (await page.request.get(path)).json();

test.describe.serial('the whole dashboard', () => {
  test('first account, wrong password, sign in', async ({ page }) => {
    const front = (await page.goto('/'))!;
    expect(front.headers()['content-security-policy']).toContain("script-src 'self'");
    expect(front.headers()['x-robots-tag']).toContain('noindex');
    expect((await page.request.get('/.dev.vars')).status()).toBe(404);
    expect((await page.request.get('/src/index.ts')).status()).toBe(404);
    await expect(page.getByRole('heading', { name: 'أول مرة: اعمل حساب المدير' })).toBeVisible();
    await look(page, '01-setup');
    await page.getByLabel('كود الإعداد').fill('wrong token wrong token');
    await page.getByLabel('اسم المستخدم').fill('owner');
    await page.getByLabel('كلمة السر').fill(PASSWORD);
    await page.getByRole('button', { name: 'إنشاء الحساب' }).click();
    await expect(page.getByRole('alert')).toContainText('كود الإعداد غلط');
    await page.getByLabel('كود الإعداد').fill('e2e-setup-token-0123456789');
    await page.getByRole('button', { name: 'إنشاء الحساب' }).click();
    await expect(page.getByRole('heading', { name: 'الرئيسية' })).toBeVisible();
    await look(page, '02-overview');

    // The cookie is out of the reach of scripts, and survives a reload.
    expect(await page.evaluate(() => document.cookie)).toBe('');
    await page.reload();
    await expect(page.getByRole('heading', { name: 'الرئيسية' })).toBeVisible();

    await nav(page, 'المزيد');
    await page.getByRole('button', { name: 'خروج', exact: true }).click();
    await look(page, '03-sign-in');
    await page.getByLabel('اسم المستخدم').fill('owner');
    await page.getByLabel('كلمة السر').fill('not the password');
    await page.getByRole('button', { name: 'دخول' }).click();
    await expect(page.getByRole('alert')).toContainText('غلط');
  });

  test('categories', async ({ page }) => {
    await signIn(page);
    await nav(page, 'الأقسام');
    await page.getByRole('button', { name: 'قسم جديد' }).click();
    await page.getByLabel('الاسم بالعربي').fill('قسم الاختبار');
    await page.getByLabel('الاسم بالإنجليزي').fill('Testing');
    await look(page, '04-category-dialog', false);
    await page.getByRole('button', { name: 'احفظ' }).click();
    await expect(page.getByRole('heading', { name: 'قسم الاختبار' })).toBeVisible();
    await look(page, '05-categories');
  });

  test('a picture: upload, crop, preview, publish rule, publish', async ({ page }) => {
    await signIn(page);
    await page.goto('/#/edit?type=image');
    await expect(page.getByText('اسحب صورة هنا')).toBeVisible();
    await look(page, '06-image-empty');
    await page.locator('input[type="file"]').setInputFiles({ name: 'a.png', mimeType: 'image/png', buffer: png(1600, 2000, true) });
    await expect(page.getByText('اتحفظ', { exact: true })).toBeVisible();
    await page.getByRole('button', { name: 'ستوري 9:16' }).click();
    await expect.poll(async () => (await api(page, '/admin/api/items?q=' + encodeURIComponent('من الاختبار'))).total).toBeDefined();
    await page.getByLabel('العنوان', { exact: true }).fill('صورة من الاختبار');
    await page.getByLabel('القسم').selectOption({ label: 'قسم الاختبار' });
    await expect(page.getByText('اتحفظ', { exact: true })).toBeVisible();

    // Religious by default: no source, no publishing.
    await page.getByRole('button', { name: 'انشر' }).click();
    await page.getByRole('dialog').getByRole('button', { name: 'انشر' }).click();
    await expect(page.getByText('ناقص قبل النشر')).toContainText('المصدر');
    await look(page, '07-image-refused');
    await page.getByLabel('المصدر', { exact: true }).fill('مصدر تجريبي');
    await page.getByLabel('اسم اللي راجع النص على المصدر').fill('مراجع تجريبي');
    await page.getByLabel('راجعت النص على مصدره').check();
    // Changing the text takes the tick back.
    await page.getByLabel('العنوان', { exact: true }).fill('صورة من الاختبار ٢');
    await expect(page.getByLabel('راجعت النص على مصدره')).not.toBeChecked();
    await page.getByLabel('راجعت النص على مصدره').check();
    await page.getByRole('button', { name: 'انشر' }).click();
    await page.getByRole('dialog').getByRole('button', { name: 'انشر' }).click();
    await expect(page.getByRole('button', { name: 'احفظ وانشر التعديل' })).toBeVisible();

    const published = (await api(page, '/v1/library?type=image')).items.find((i: any) => i.title === 'صورة من الاختبار ٢');
    expect(published.image.width / published.image.height).toBeCloseTo(9 / 16, 2);
    expect(published.image.url).toMatch(/\.webp$/);
    expect(published.thumb.width).toBeLessThanOrEqual(480);
    expect(published.image.bytes).toBeLessThanOrEqual(400_000);
    expect(published.thumb.bytes).toBeLessThanOrEqual(60_000);
    await look(page, '08-image-published');
    if (test.info().project.name === 'phone') {
      await page.getByRole('button', { name: 'معاينة' }).click();
      await look(page, '09-image-preview', false);
    }
  });

  test('an article: blocks, autosave, move, preview, conflict', async ({ page, browser }) => {
    await signIn(page);
    await page.goto('/#/new');
    await look(page, '10-new');
    await page.getByRole('link', { name: 'مقال جديد' }).click();
    await page.getByLabel('العنوان', { exact: true }).fill('مقال من الاختبار');
    await page.getByRole('textbox', { name: 'فقرة' }).fill('الفقرة الأولى من المقال التجريبي.');
    await page.getByRole('button', { name: 'ضيف عنوان فرعي' }).click();
    await page.getByRole('textbox', { name: 'عنوان فرعي' }).fill('عنوان جانبي');
    await page.getByRole('button', { name: 'لفوق' }).nth(1).click();
    await page.getByRole('button', { name: 'ضيف اقتباس' }).click();
    await page.getByRole('textbox', { name: 'اقتباس', exact: true }).fill('نص مقتبس تجريبي');
    await page.getByLabel('مصدر الاقتباس').fill('كتاب تجريبي');
    await page.getByRole('button', { name: 'ضيف بند' }).click();
    await page.getByRole('textbox', { name: 'بند' }).fill('بند أول');
    await page.getByLabel('فيه نص ديني').uncheck();
    await expect(page.getByText('اتحفظ', { exact: true })).toBeVisible();
    await expect(page).toHaveURL(/#\/item\//);
    const id = page.url().split('/').pop()!;
    const item = (await api(page, `/admin/api/items/${id}`)).item;
    expect(item.body.map((b: any) => b.t)).toEqual(['h', 'p', 'quote', 'li']);
    expect(item.state).toBe('draft');
    await look(page, '11-article');
    if (test.info().project.name === 'phone') {
      await page.getByRole('button', { name: 'معاينة' }).click();
      await look(page, '12-article-preview');
      await page.getByRole('button', { name: 'تحرير' }).click();
    }

    // The same draft in a second window, saved first there.
    const other = await browser.newContext({ storageState: await page.context().storageState(), baseURL: test.info().project.use.baseURL });
    const second = await other.newPage();
    await second.goto(`/#/item/${id}`);
    await second.getByLabel('العنوان', { exact: true }).fill('عنوان من الجهاز التاني');
    await expect(second.getByText('اتحفظ', { exact: true })).toBeVisible();
    await other.close();
    await page.getByLabel('العنوان', { exact: true }).fill('عنوان من الجهاز الأول');
    await expect(page.getByRole('button', { name: 'احفظ نسختي فوقها' })).toBeVisible();
    await look(page, '13-conflict', false);
    await page.getByRole('button', { name: 'احفظ نسختي فوقها' }).click();
    await expect(page.getByText('اتحفظ', { exact: true })).toBeVisible();
    expect((await api(page, `/admin/api/items/${id}`)).item.title).toBe('عنوان من الجهاز الأول');

    // Leaving saves a draft at once.
    await page.getByLabel('ملخص قصير (اختياري)').fill('ملخص أخير');
    await nav(page, 'المحتوى');
    await expect(page.getByRole('heading', { name: 'المحتوى' })).toBeVisible();
    expect((await api(page, `/admin/api/items/${id}`)).item.summary).toBe('ملخص أخير');
  });

  test('list, search, filters, pin, hide, trash and restore', async ({ page }) => {
    await signIn(page);
    await nav(page, 'المحتوى');
    await expect(page.getByRole('status').filter({ hasText: 'عدد العناصر' })).toBeVisible();
    await look(page, '14-list');
    await page.getByRole('searchbox').fill('من الجهاز');
    await expect(page.getByRole('status').filter({ hasText: 'عدد العناصر' })).toHaveText('عدد العناصر: ١');
    await page.getByRole('searchbox').fill('');
    await page.getByLabel('النوع').selectOption('image');
    await page.getByLabel('الحالة').selectOption('published');
    await page.getByRole('link', { name: /صورة من الاختبار/ }).click();
    await page.getByRole('button', { name: 'ثبّت فوق' }).click();
    await expect(page.getByRole('button', { name: 'شيل التثبيت' })).toBeVisible();
    await page.getByRole('button', { name: 'اخفِ' }).click();
    await expect(page.getByRole('button', { name: 'انشر' })).toBeVisible();
    await page.getByRole('button', { name: 'احذف' }).click();
    await look(page, '15-confirm', false);
    await page.getByRole('dialog').getByRole('button', { name: 'أيوه' }).click();
    await expect(page.getByRole('heading', { name: 'المحتوى' })).toBeVisible();
    await page.goto('/#/items?state=trash');
    await page.getByRole('link', { name: /صورة من الاختبار/ }).click();
    await expect(page.getByRole('button', { name: 'استرجاع' })).toBeVisible();
    await look(page, '16-trashed-item');
    await page.getByRole('button', { name: 'استرجاع' }).click();
    await expect(page.getByRole('button', { name: 'انشر' })).toBeVisible();
  });

  test('statistics: empty, then with numbers', async ({ page }) => {
    await signIn(page);
    await page.goto('/#/stats');
    await expect(page.getByText('لسه مفيش أرقام')).toBeVisible();
    await look(page, '17a-stats-empty');
    const shares = { app: 2, 'hadith-65906@whatsapp': 4, 'hadith-65906@copy': 2, 'hadith-4201@text': 3, 'quran-20-25@save': 1, [`lib:${'0'.repeat(36)}`]: 3 };
    const sent = await page.request.post('/v1/count', { data: { schema: 1, install: true, open: true, shares } });
    expect(sent.status()).toBe(204);
    await page.reload();
    await expect(page.getByRole('heading', { name: 'التحميلات' })).toBeVisible();
    await expect(page.locator('.chart i')).toHaveCount(30);
    await expect(page.getByText(/صورة واتساب/).first()).toBeVisible();
    await expect(page.locator('.top .dhikr').first()).toBeVisible();
    await look(page, '17b-stats');
    await page.setViewportSize({ width: 360, height: 740 });
    await look(page, '17c-stats-360');
  });

  test('messages, switches and the Hijri correction', async ({ page }) => {
    await signIn(page);
    await nav(page, 'التطبيق');
    await page.getByRole('link', { name: 'رسالة جديدة' }).click();
    await page.getByLabel('العنوان', { exact: true }).fill(`رسالة تجريبية ${test.info().project.name}`);
    await page.getByLabel('النص', { exact: true }).fill('نص تجريبي للرسالة.');
    await page.getByLabel('فيه نص ديني').uncheck();
    await look(page, '28-compose');
    await expect(page.getByText(/^(false|0)$/)).toHaveCount(0);
    await page.getByRole('button', { name: 'ابعت الرسالة' }).click();
    await expect(page.getByText('ظاهرة دلوقتي')).toBeVisible();
    await look(page, '29-messages');
    await expect(page.getByText(/^(false|0)$/)).toHaveCount(0);

    // A notification asks a second time, and says what it will send.
    await page.getByRole('link', { name: 'انسخها رسالة جديدة' }).click();
    await page.getByLabel('ابعتها إشعار كمان').check();
    await page.getByLabel('فيه نص ديني').uncheck();
    const day = new Date(Date.now() + 2 * 86400_000).toISOString().slice(0, 10);
    await page.getByLabel('تبدأ').fill(`${day}T12:00`);
    await page.getByLabel('تنتهي').fill(`${day}T20:00`);
    await page.getByRole('button', { name: 'ابعت الرسالة' }).click();
    await expect(page.getByRole('dialog')).toContainText('رسالة تجريبية');
    await look(page, '30-confirm-notification', false);
    await page.getByRole('dialog').getByRole('button', { name: 'ابعت' }).click();
    await expect(page.getByText('مجدولة')).toBeVisible();
    const sent = (await api(page, '/admin/api/messages')).messages.find((m: any) => m.notify);
    expect(sent.startsAt).toBe(`${day}T10:00:00.000Z`);

    await page.goto('/#/switches');
    await page.getByLabel('شغالة').nth(1).uncheck();
    await page.getByLabel('السبب اللي هيظهر للمستخدم').nth(1).fill('صيانة تجريبية');
    await page.getByRole('button', { name: 'احفظ المفاتيح' }).click();
    await page.getByRole('dialog').getByRole('button', { name: 'أيوه' }).click();
    await expect.poll(async () => (await api(page, '/v1/app')).switches.library?.on).toBe(false);
    await look(page, '31-switches');
    await page.getByLabel('Android', { exact: true }).fill('1.11.0');
    await page.getByRole('button', { name: 'أعلن إصدار أندرويد' }).click();
    await expect(page.getByLabel('أقدم من إصدار')).toHaveValue('1.11.0');

    await page.goto('/#/hijri');
    await page.getByLabel('التصحيح بالأيام').selectOption('-1');
    await page.getByRole('button', { name: 'احفظ' }).click();
    await expect(page.getByRole('button', { name: 'شيل' })).toBeVisible();
    await look(page, '32-hijri');

    // A week before Ramadan the page says so and offers that month.
    await page.clock.setFixedTime(new Date('2027-02-01T10:00:00Z'));
    await page.reload();
    await expect(page.getByText(/قرب شهر رمضان/)).toBeVisible();
    await expect(page.getByLabel('الشهر الهجري')).toHaveValue('9');
    await look(page, '36-hijri-near');
    await page.clock.setSystemTime(new Date());

    await page.goto('/#/');
    await expect(page.getByRole('heading', { name: 'على التطبيق دلوقتي' })).toBeVisible();
    await look(page, '33-overview-app');
    await expect(page.getByText(/^(false|0)$/)).toHaveCount(0);
  });

  test('backup, history, admins, English and dark', async ({ page }) => {
    await signIn(page);
    await nav(page, 'المزيد');
    await expect(page.getByRole('heading', { name: 'نسخة احتياطية' })).toBeVisible();
    await look(page, '17-more');
    const [download] = await Promise.all([page.waitForEvent('download'), page.getByRole('button', { name: 'نزّل نسخة كاملة بالصور' }).click()]);
    const zip = readFileSync((await download.path())!);
    expect(zip.subarray(0, 4).toString('binary')).toBe('PK\x03\x04');
    const messages = async () => (await api(page, '/admin/api/messages')).messages.length;
    const before = await messages();
    expect(before).toBeGreaterThan(0);
    await page.getByLabel('استبدل العناصر').check();
    await page.getByLabel('استرجاع من نسخة').setInputFiles({ name: 'backup.zip', mimeType: 'application/zip', buffer: zip });
    await expect(page.getByText('الاستيراد خلص')).toContainText('٠ فيه مشكلة');
    // The messages that are here already are not doubled.
    expect(await messages()).toBe(before);

    await page.getByRole('button', { name: 'ضيف مدير' }).click();
    await page.getByLabel('اسم المستخدم').fill('second');
    await page.getByLabel('كلمة السر الجديدة').fill('another long password');
    await page.getByLabel('كلمة السر الحالية').fill(PASSWORD);
    await page.getByRole('button', { name: 'احفظ' }).click();
    await expect(page.getByRole('button', { name: 'شيل المدير second' })).toBeVisible();

    await page.goto('/#/history');
    await expect(page.getByRole('heading', { name: 'السجل' })).toBeVisible();
    await look(page, '18-history', false);

    await nav(page, 'المزيد');
    await page.getByRole('button', { name: 'English' }).click();
    await expect(page.locator('html')).toHaveAttribute('dir', 'ltr');
    await page.getByRole('button', { name: 'Dark' }).click();
    await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
    await look(page, '19-more-en-dark');
    await page.goto('/#/');
    await look(page, '20-overview-en-dark');
    await page.goto('/#/items');
    await expect(page.getByRole('heading', { name: 'Content' })).toBeVisible();
    await look(page, '21-list-en-dark');
    await page.getByRole('link', { name: /صورة تجريبية 1/ }).click();
    await expect(page.getByRole('button', { name: 'Save and publish changes' })).toBeVisible();
    await look(page, '22-editor-en-dark');
    await page.setViewportSize({ width: 360, height: 740 });
    await look(page, '23-editor-360');
    for (const [hash, name] of [['#/', '24-overview-360'], ['#/items', '25-list-360'], ['#/categories', '26-categories-360'], ['#/stats', '26a-stats-en-360'], ['#/more', '27-more-360']]) {
      await page.goto(`/${hash}`);
      await expect(page.locator('main h1')).toBeVisible();
      await look(page, name);
    }
  });

  test('what people send: approve words and a picture, answer a report', async ({ page }) => {
    // As the app sends: no Origin, and the header of its own. Plain test words only.
    const send = async (options: Parameters<typeof page.request.post>[1]) => {
      const answer = await page.request.post('/v1/submissions', { ...options, headers: { 'X-Adhkari': '1' } });
      expect(answer.status(), await answer.text()).toBe(201);
    };
    const words = { schema: 1, agree: true, source: 'مصدر تجريبي', name: 'اسم تجريبي' };
    await send({ data: { ...words, kind: 'text', type: 'saying', title: 'مشاركة تجريبية', text: 'كلام تجريبي من مستخدم.' } });
    await send({ multipart: { fields: JSON.stringify({ ...words, kind: 'image', title: 'صورة من مستخدم' }), picture: { name: 'p.png', mimeType: 'image/png', buffer: png(600, 800) } } });
    const live = (await api(page, '/v1/library')).items[0];
    await send({ data: { schema: 1, kind: 'report', itemId: live.id, reason: 'other', note: 'ملاحظة تجريبية' } });

    await signIn(page);
    await expect(page.locator('nav.dock .badge')).toHaveText('٣');
    await nav(page, 'الوارد');
    await expect(page.getByRole('heading', { name: 'مشاركة تجريبية' })).toBeVisible();
    await look(page, '40-inbox');

    // A religious text is not published without its source and who checked it.
    await page.locator('li', { hasText: 'مشاركة تجريبية' }).getByRole('link', { name: 'راجع وانشر' }).click();
    await page.getByRole('button', { name: 'انشر', exact: true }).click();
    await expect(page.getByText('ناقص قبل النشر')).toBeVisible();
    await page.getByLabel('فيه نص ديني').uncheck();
    await look(page, '41-inbox-check');
    await page.getByRole('button', { name: 'انشر', exact: true }).click();
    await expect(page.getByRole('heading', { name: 'مشاركات الناس' })).toBeVisible();

    await page.locator('li', { hasText: 'صورة من مستخدم' }).getByRole('link', { name: 'راجع وانشر' }).click();
    await page.getByLabel('فيه نص ديني').uncheck();
    await page.getByRole('button', { name: 'انشر', exact: true }).click();
    await expect(page.getByRole('heading', { name: 'مشاركات الناس' })).toBeVisible();
    const titles = (await api(page, '/v1/library')).items.map((i: any) => i.title);
    expect(titles).toEqual(expect.arrayContaining(['مشاركة تجريبية', 'صورة من مستخدم']));

    await page.getByRole('button', { name: 'البلاغ مش صحيح' }).click();
    await expect(page.getByText('مفيش حاجة مستنية.')).toBeVisible();
    await page.getByRole('button', { name: 'اللي اتقرر' }).click();
    await look(page, '42-inbox-decided');
  });

  test('order and preview, several at once, and a planned publishing', async ({ page }) => {
    await signIn(page);
    await page.goto('/#/shelf');
    await expect(page.locator('.screen figure').first()).toBeVisible();
    const titles = async () => (await api(page, '/v1/library')).items.map((i: any) => i.title);
    const before = await titles();
    await page.getByRole('button', { name: `لأول القايمة` }).last().click();
    await expect.poll(titles).not.toEqual(before);
    await look(page, '43-shelf');

    await page.goto('/#/items?state=published');
    await page.getByRole('button', { name: 'اختار أكتر من واحد' }).click();
    await page.locator('.pick').first().check();
    await expect(page.getByText('متحدد: ١')).toBeVisible();
    await look(page, '44-bulk');
    await page.getByRole('button', { name: 'ثبّت', exact: true }).click();
    await page.getByRole('dialog').getByRole('button', { name: 'أيوه' }).click();
    await expect(page.getByText('اتعمل على ١')).toBeVisible();

    await page.goto('/#/items?state=draft');
    await page.getByRole('link', { name: /مسودة مقال تجريبي/ }).click();
    await page.getByRole('button', { name: 'ميعاد للنشر' }).click();
    await page.getByRole('dialog').getByRole('button', { name: 'احفظ' }).click();
    await expect(page.getByText('ناقص قبل النشر').or(page.getByText('هيتنشر لوحده'))).toBeVisible();
    await look(page, '45-schedule');
  });

  test('the most shared, reciter pictures and the connection check', async ({ page }) => {
    await signIn(page);
    await page.goto('/#/popular');
    await expect(page.getByRole('heading', { name: 'الأكثر مشاركة' })).toBeVisible();
    await page.getByRole('button', { name: 'ثبّت' }).first().click();
    await expect(page.getByRole('button', { name: 'شيل', exact: true })).toBeVisible();
    expect((await api(page, '/v1/popular')).pinned).toHaveLength(1);
    await look(page, '46-popular');

    await page.goto('/#/reciters');
    await expect(page.getByRole('heading', { name: 'القراء' })).toBeVisible();
    const chooser = page.waitForEvent('filechooser');
    await page.getByRole('button', { name: 'حط صورة' }).first().click();
    await (await chooser).setFiles({ name: 'face.png', mimeType: 'image/png', buffer: png(700, 900) });
    await page.getByRole('dialog').getByLabel('المصدر أو الإذن').fill('إذن تجريبي');
    await look(page, '47-reciter-dialog', false);
    await page.getByRole('dialog').getByRole('button', { name: 'احفظ' }).click();
    await expect(page.getByText('إذن تجريبي')).toBeVisible();
    expect(Object.keys((await api(page, '/v1/app')).reciters)).toHaveLength(1);
    await look(page, '48-reciters', false);

    await page.goto('/#/messages');
    await page.getByRole('button', { name: 'فحص الاتصال' }).click();
    await expect(page.getByText('ضيف السر')).toBeVisible();
    await look(page, '49-push-check');
  });

  test('a reviewer: the review page, and nothing of the app', async ({ page }) => {
    await signIn(page);
    // As the dashboard's own requests: the server refuses a change without its origin.
    const headers = { 'X-Adhkari': '1', Origin: new URL(page.url()).origin };
    const row = (id: string) => ({
      'المعرّف': id, 'الوقت': 'صباح', 'النص': `نص تجريبي ${id}`, 'الآيات': '', 'التخريج': 'مصدر تجريبي',
      'نص الحديث في المصدر': 'كلام تجريبي كامل', 'القرار': '', 'اسم المراجع': '', 'الحكم': '', 'من حكم به': '', 'بصمة (لا تغيّرها)': `hash-${id}`,
    });
    const sheet = { sheet: 'adhkar', columns: Object.keys(row('x')), rows: ['a-1', 'a-2'].map((id, ord) => ({ ord, data: row(id), level: 'A', note: 'ملاحظة' })) };
    const uploaded = await page.request.post('/admin/api/review', { headers, data: sheet });
    expect(uploaded.ok(), await uploaded.text()).toBe(true);
    const added = await page.request.post('/admin/api/admins', { headers, data: { username: 'reader', password: 'reader password 1', role: 'reviewer', current: PASSWORD } });
    expect(added.ok()).toBe(true);

    await nav(page, 'المزيد');
    await page.getByRole('button', { name: 'خروج', exact: true }).click();
    await page.getByLabel('اسم المستخدم').fill('reader');
    await page.getByLabel('كلمة السر').fill('reader password 1');
    await page.getByRole('button', { name: 'دخول' }).click();
    await expect(page.locator('nav.dock')).toBeVisible();
    await expect(page.locator('nav.dock').getByRole('link', { name: 'التطبيق' })).toHaveCount(0);
    await look(page, '34-reviewer-home');
    for (const hash of ['#/messages', '#/compose', '#/switches', '#/hijri', '#/stats']) {
      await page.goto(`/${hash}`);
      await expect(page.locator('main h1')).toBeVisible();
      await expect(page.getByRole('heading', { name: 'رسالة جديدة' })).toHaveCount(0);
      await expect(page.getByRole('heading', { name: 'المفاتيح والإصدار' })).toHaveCount(0);
    }
    for (const path of ['messages', 'app', 'stats?days=30']) expect((await page.request.get(`/admin/api/${path}`)).status()).toBe(403);
    for (const [path, data] of [['messages', {}], ['messages/test', {}], ['messages/x/stop', {}]] as const) {
      expect((await page.request.post(`/admin/api/${path}`, { headers, data })).status()).toBe(403);
    }
    for (const path of ['app/switches', 'app/hijri', 'app/latest']) {
      expect((await page.request.put(`/admin/api/${path}`, { headers, data: {} })).status()).toBe(403);
    }
    await nav(page, 'المراجعة');
    await expect(page.getByText('نص تجريبي a-1').first()).toBeVisible();
    await look(page, '35-reviewer-review');
    // One record at a time: a key moves on, and a number only chooses a decision.
    await page.keyboard.press('j');
    await expect(page.getByRole('heading', { name: 'a-2' })).toBeVisible();
    await page.keyboard.press('1');
    await expect(page.getByRole('button', { name: 'معتمد' })).toBeFocused();
    await page.keyboard.press('k');
    await expect(page.getByRole('heading', { name: 'a-1' })).toBeVisible();
    await page.getByRole('link', { name: 'القايمة والملفات' }).click();
    await expect(page.getByRole('link', { name: 'ابدأ المراجعة' })).toBeVisible();
    await look(page, '36-reviewer-list');
  });
});
