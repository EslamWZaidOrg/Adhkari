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
    await nav(page, 'إضافة');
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
    await nav(page, 'الإحصائيات');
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

  test('backup, history, admins, English and dark', async ({ page }) => {
    await signIn(page);
    await nav(page, 'المزيد');
    await expect(page.getByRole('heading', { name: 'نسخة احتياطية' })).toBeVisible();
    await look(page, '17-more');
    const [download] = await Promise.all([page.waitForEvent('download'), page.getByRole('button', { name: 'نزّل نسخة كاملة بالصور' }).click()]);
    const zip = readFileSync((await download.path())!);
    expect(zip.subarray(0, 4).toString('binary')).toBe('PK\x03\x04');
    await page.getByLabel('استبدل العناصر').check();
    await page.getByLabel('استرجاع من نسخة').setInputFiles({ name: 'backup.zip', mimeType: 'application/zip', buffer: zip });
    await expect(page.getByText('الاستيراد خلص')).toContainText('٠ فيه مشكلة');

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
});
