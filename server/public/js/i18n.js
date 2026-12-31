// Every string of the dashboard: [Arabic, English].
const S = {
  appName: ['مكتبة أذكاري', 'Adhkari library'],
  home: ['الرئيسية', 'Overview'], library: ['المحتوى', 'Content'], add: ['إضافة', 'New'], sections: ['الأقسام', 'Categories'], more: ['المزيد', 'More'],
  signIn: ['دخول', 'Sign in'], username: ['اسم المستخدم', 'User name'], password: ['كلمة السر', 'Password'],
  firstTitle: ['أول مرة: اعمل حساب المدير', 'First time: create the admin account'],
  setupToken: ['كود الإعداد', 'Setup token'],
  setupTokenHint: ['القيمة اللي حطيتها في SETUP_TOKEN. بتشتغل مرة واحدة بس.', 'The value you set as SETUP_TOKEN. It works once.'],
  passwordRule: ['١٠ حروف على الأقل', 'At least 10 characters'],
  usernameRule: ['من ٣ لـ ٣٢ حرف أو رقم، من غير مسافات', '3 to 32 letters or digits, no spaces'],
  createAccount: ['إنشاء الحساب', 'Create account'],
  language: ['English', 'عربي'], light: ['فاتح', 'Light'], dark: ['داكن', 'Dark'], theme: ['المظهر', 'Theme'],
  published: ['منشور', 'Published'], draft: ['مسودة', 'Draft'], hidden: ['مخفي', 'Hidden'], trash: ['المحذوفات', 'Trash'],
  storage: ['المساحة المستخدمة', 'Storage used'], files: ['عدد الملفات: {n}', 'Files: {n}'], of: ['من', 'of'],
  recent: ['آخر اللي حصل', 'Recent activity'], allHistory: ['السجل كله', 'Full history'], history: ['السجل', 'History'],
  nothingYet: ['لسه مفيش حاجة.', 'Nothing yet.'],
  newImage: ['صورة جديدة', 'New picture'], newArticle: ['مقال جديد', 'New article'], whatNew: ['هتضيف إيه؟', 'What are you adding?'],
  image: ['صورة', 'Picture'], article: ['مقال', 'Article'],
  search: ['ابحث في العنوان أو الملخص', 'Search titles and summaries'],
  allTypes: ['كل الأنواع', 'All types'], allSections: ['كل الأقسام', 'All categories'], noSection: ['من غير قسم', 'No category'], allStates: ['كل الحالات', 'All states'],
  type: ['النوع', 'Type'], section: ['القسم', 'Category'], state: ['الحالة', 'State'],
  noItems: ['مفيش حاجة هنا.', 'Nothing here.'], untitled: ['من غير عنوان', 'Untitled'],
  count: ['عدد العناصر: {n}', 'Items: {n}'], prev: ['السابق', 'Previous'], next: ['التالي', 'Next'], pinned: ['مثبت', 'Pinned'],
  edit: ['تحرير', 'Edit'], preview: ['معاينة', 'Preview'], back: ['رجوع', 'Back'],
  title: ['العنوان', 'Title'], summary: ['ملخص قصير (اختياري)', 'Short summary (optional)'],
  picture: ['الصورة', 'Picture'], cover: ['صورة الغلاف (اختياري)', 'Cover picture (optional)'],
  dropHere: ['اسحب صورة هنا، أو الصقها، أو اختارها', 'Drop, paste or choose a picture'],
  choose: ['اختار صورة', 'Choose a picture'], replace: ['غيّر الصورة', 'Change'], remove: ['شيل الصورة', 'Remove'],
  cropAs: ['شكل الصورة', 'Shape'], cropNone: ['زي ما هي', 'As it is'], crop916: ['ستوري 9:16', 'Story 9:16'], crop11: ['مربع 1:1', 'Square 1:1'],
  cropMove: ['حرّك القص', 'Move the crop'],
  cropHint: ['9:16 أنسب لحالة واتساب، و1:1 للمنشور.', '9:16 suits a Status, 1:1 a post.'],
  uploading: ['بيجهّز الصورة…', 'Preparing the picture…'],
  body: ['المقال', 'Article'], addBlock: ['ضيف', 'Add'],
  h: ['عنوان فرعي', 'Heading'], p: ['فقرة', 'Paragraph'], quote: ['اقتباس', 'Quote'], li: ['بند', 'List item'],
  quoteSource: ['مصدر الاقتباس', 'Source of the quote'], moveUp: ['لفوق', 'Move up'], moveDown: ['لتحت', 'Move down'], delete: ['حذف', 'Delete'],
  religious: ['فيه نص ديني (آية أو حديث أو ذكر أو دعاء أو حكم)', 'Holds religious text (verse, hadith, dhikr, supplication or ruling)'],
  neverFills: ['اللوحة عمرها ما بتكتب أو بتصحّح نص ديني. انقل النص من مصدره زي ما هو، وراجعه بنفسك.', 'The dashboard never writes or corrects religious text. Copy it exactly from its source and check it yourself.'],
  source: ['المصدر', 'Source'], sourceHint: ['مثلًا: اسم الكتاب ورقم الصفحة أو الحديث', 'For example the book and the page or number'],
  sourceUrl: ['لينك المصدر (اختياري، https)', 'Link to the source (optional, https)'],
  reviewedBy: ['اسم اللي راجع النص على المصدر', 'Who checked the text against the source'],
  confirmReview: ['راجعت النص على مصدره', 'I checked the text against its source'],
  publish: ['انشر', 'Publish'], saveChanges: ['احفظ وانشر التعديل', 'Save and publish changes'], save: ['احفظ', 'Save'],
  hide: ['اخفِ', 'Hide'], unpublish: ['رجّعه مسودة', 'Back to draft'], pin: ['ثبّت فوق', 'Pin to top'], unpin: ['شيل التثبيت', 'Unpin'],
  toTrash: ['احذف', 'Delete'], restore: ['استرجاع', 'Restore'], deleteForever: ['حذف نهائي', 'Delete for good'],
  trashNote: ['المحذوف بيفضل ٣٠ يوم وبعدها بيتمسح لوحده.', 'Deleted items are kept 30 days, then removed.'],
  saved: ['اتحفظ', 'Saved'], saving: ['بيحفظ…', 'Saving…'], unsaved: ['فيه تعديلات لسه ما اتحفظتش', 'Unsaved changes'],
  newNotSaved: ['لسه ما اتحفظش', 'Not saved yet'], saveFailed: ['الحفظ فشل', 'Saving failed'],
  autosaveOn: ['المسودة بتتحفظ لوحدها.', 'Drafts save by themselves.'],
  liveNote: ['ده منشور: التعديل مش بيظهر للناس غير لما تدوس «احفظ وانشر التعديل».', 'This is public: changes go out only when you press “Save and publish changes”.'],
  conflict: ['حد تاني عدّل العنصر ده بعد ما فتحته.', 'Someone else changed this after you opened it.'],
  loadTheirs: ['افتح نسختهم', 'Open their version'], keepMine: ['احفظ نسختي فوقها', 'Keep mine'],
  cannotPublish: ['ناقص قبل النشر:', 'Needed before publishing:'],
  miss_title: ['العنوان', 'a title'], miss_image: ['الصورة', 'the picture'], miss_body: ['نص المقال', 'the text'],
  miss_source: ['المصدر', 'the source'], miss_reviewedBy: ['اسم المراجع', 'the reviewer’s name'], miss_review: ['علامة «راجعت النص على مصدره»', 'the “I checked” tick'],
  donePublish: ['اتنشر', 'Published'], doneHide: ['اتخفى', 'Hidden'], doneDraft: ['بقى مسودة', 'Now a draft'], doneTrash: ['اتنقل للمحذوفات', 'Moved to the trash'],
  doneRestore: ['رجع كمسودة', 'Restored as a draft'], done: ['تم', 'Done'],
  confirmTrash: ['تنقله للمحذوفات؟ مش هيظهر للناس.', 'Move to the trash? People will no longer see it.'],
  confirmForever: ['تمسحه نهائي؟ مفيش رجوع.', 'Delete for good? This cannot be undone.'],
  leaveUnsaved: ['تسيب الصفحة من غير ما تحفظ التعديلات؟', 'Leave without saving your changes?'],
  cancel: ['إلغاء', 'Cancel'], yes: ['أيوه', 'Yes'],
  newSection: ['قسم جديد', 'New category'], nameAr: ['الاسم بالعربي', 'Arabic name'], nameEn: ['الاسم بالإنجليزي', 'English name'],
  rename: ['تعديل الاسم', 'Rename'], notEmpty: ['القسم فيه عناصر. انقلها الأول.', 'The category is not empty. Move its items first.'],
  confirmSection: ['تمسح القسم؟', 'Delete the category?'], noSections: ['لسه مفيش أقسام.', 'No categories yet.'],
  account: ['الحساب', 'Account'], changePassword: ['تغيير كلمة السر', 'Change password'], currentPassword: ['كلمة السر الحالية', 'Current password'], newPassword: ['كلمة السر الجديدة', 'New password'],
  signOut: ['خروج', 'Sign out'], signOutAll: ['خروج من كل الأجهزة', 'Sign out everywhere'],
  admins: ['المديرين', 'Admins'], addAdmin: ['ضيف مدير', 'Add an admin'], removeAdmin: ['شيل المدير', 'Remove'], you: ['(أنت)', '(you)'],
  backup: ['نسخة احتياطية', 'Backup'], backupNote: ['خد نسخة كل فترة واحفظها عندك.', 'Take a copy now and then and keep it.'],
  exportZip: ['نزّل نسخة كاملة بالصور', 'Download everything with pictures'], exportJson: ['البيانات بس (JSON)', 'Data only (JSON)'],
  importFile: ['استرجاع من نسخة', 'Restore from a backup'], overwrite: ['استبدل العناصر الموجودة بنفس الرقم', 'Replace items that already exist'],
  importDone: ['الاستيراد خلص: {added} جديد، {updated} اتحدّث، {skipped} زي ما هو، {drafted} رجع مسودة، {errors} فيه مشكلة.', 'Import done: {added} added, {updated} updated, {skipped} skipped, {drafted} set to draft, {errors} failed.'],
  working: ['شغال…', 'Working…'],
  // Statistics.
  stats: ['الإحصائيات', 'Statistics'],
  statsNote: ['«نشطين» يعني الموبايلات اللي فتحت التطبيق في اليوم ده، والأرقام تقريبية.', '“Active” counts phones that opened the app that day; numbers are approximate.'],
  noStats: ['لسه مفيش أرقام. هتظهر أول ما الناس تستخدم التطبيق.', 'No numbers yet. They show up once people use the app.'],
  way_whatsapp: ['صورة واتساب', 'WhatsApp picture'], way_telegram: ['تيليجرام', 'Telegram'], way_facebook: ['فيسبوك', 'Facebook'],
  way_instagram: ['إنستجرام', 'Instagram'], way_messenger: ['ماسنجر', 'Messenger'], way_other: ['صورة لتطبيق تاني', 'Picture, another app'],
  way_text: ['نص مكتوب', 'Sent as text'], way_copy: ['نسخ', 'Copied'], way_save: ['حفظ صورة', 'Saved picture'], way_file: ['ملف التطبيق', 'App file'],
  way_unknown: ['غير معروف (نسخة قديمة)', 'Unknown (older version)'],
  installs: ['التحميلات', 'Installs'], activePhones: ['نشطين', 'Active'], shares: ['المشاركات', 'Shares'],
  today: ['النهارده', 'Today'], last7: ['آخر ٧ أيام', 'Last 7 days'], allTime: ['من الأول', 'All time'],
  activeToday: ['نشطين النهارده', 'Active today'], average7: ['متوسط آخر ٧ أيام', '7-day average'],
  last30: ['النشطين في آخر ٣٠ يوم', 'Active over the last 30 days'], highest: ['أعلى يوم: {n}', 'Highest day: {n}'],
  topShared: ['أكتر حاجات اتشاركت', 'Most shared'], sharedApp: ['مشاركة التطبيق نفسه', 'The app itself'],
  // History.
  a_create: ['أضاف', 'added'], a_update: ['عدّل', 'edited'], a_publish: ['نشر', 'published'], a_hide: ['أخفى', 'hid'], a_unpublish: ['رجّع مسودة', 'unpublished'],
  a_pin: ['ثبّت', 'pinned'], a_unpin: ['شال تثبيت', 'unpinned'], a_trash: ['حذف', 'deleted'], a_restore: ['استرجع', 'restored'], a_delete: ['مسح نهائي', 'removed for good'],
  a_category_add: ['أضاف قسم', 'added a category'], a_category_rename: ['غيّر اسم قسم', 'renamed a category'], a_category_order: ['رتّب الأقسام', 'reordered categories'], a_category_delete: ['مسح قسم', 'deleted a category'],
  a_admin_add: ['أضاف مدير', 'added an admin'], a_admin_remove: ['شال مدير', 'removed an admin'], a_password_change: ['غيّر كلمة السر', 'changed the password'], a_import: ['استورد', 'imported'],
  // Errors.
  e_bad_login: ['الاسم أو كلمة السر غلط.', 'Wrong name or password.'],
  e_too_many_attempts: ['محاولات كتير. استنى ربع ساعة وجرّب تاني.', 'Too many tries. Wait a quarter of an hour.'],
  e_bad_setup_token: ['كود الإعداد غلط.', 'Wrong setup token.'], e_setup_token_missing: ['لسه SETUP_TOKEN مش متحدد (١٦ حرف على الأقل). راجع ملف الشرح.', 'SETUP_TOKEN is not set (16 characters or more).'],
  e_setup_token_used: ['الكود ده اتستخدم قبل كده. حط قيمة جديدة في SETUP_TOKEN.', 'This token was used before. Set a new one.'],
  e_weak_password: ['كلمة السر لازم ١٠ حروف على الأقل.', 'The password needs at least 10 characters.'],
  e_bad_username: ['اسم المستخدم من ٣ لـ ٣٢ حرف من غير مسافات.', 'The name needs 3 to 32 characters without spaces.'],
  e_bad_password: ['كلمة السر الحالية غلط.', 'The current password is wrong.'], e_username_taken: ['الاسم ده موجود.', 'That name is taken.'],
  e_too_large: ['الملف أو النص أكبر من المسموح.', 'That is too large.'], e_too_long: ['النص أطول من المسموح.', 'The text is too long.'], e_too_many_blocks: ['أقصى حاجة ٢٠٠ جزء.', 'At most 200 blocks.'],
  e_https_only: ['اللينك لازم يبدأ بـ https://', 'The link must start with https://'], e_unsupported_image: ['نوع الصورة مش مدعوم.', 'That kind of picture is not supported.'],
  e_bad_image: ['الصورة مش سليمة.', 'The picture is damaged.'], e_image_too_big: ['مقاس الصورة كبير.', 'The picture is too big.'], e_storage_full: ['المساحة المجانية للصور (حوالي ٩٥٠ ميجا) خلصت. امسح عناصر قديمة «حذف نهائي» من المحذوفات وحاول تاني.', 'The free space for pictures (about 950 MB) is full. Delete old items for good from the trash, then try again.'],
  e_daily_limit: ['وصلت لحد الرفع المجاني النهارده (١٠٠٠ ملف). جرّب تاني بكرة.', 'The free limit of 1,000 files a day is reached. Try again tomorrow.'],
  storageAlmost: ['المساحة المجانية للصور قربت تخلص. خد نسخة احتياطية وامسح القديم.', 'The free space for pictures is nearly full. Take a backup and delete old items.'],
  e_network: ['مفيش اتصال بالسيرفر.', 'The server cannot be reached.'], e_not_found: ['مش موجود.', 'Not found.'], e_other: ['حصلت مشكلة ({code}).', 'Something went wrong ({code}).'],
  e_bad_zip: ['الملف ده مش نسخة احتياطية سليمة.', 'This is not a backup file.'],
  // The content review section.
  review: ['المراجعة', 'Review'],
  r_adhkar: ['الأذكار', 'Adhkar'],
  r_translation: ['الترجمة', 'Translation'],
  r_upload: ['ارفع ورقة', 'Upload sheet'],
  r_download: ['نزّل الملف المتعبي', 'Download filled sheet'],
  r_approveAll: ['اعتماد الكل', 'Approve all'],
  r_allConfirm: [
    'هتعتمد اللي لسه من غير قرار ({n}) باسمك، من غير ما تفتحهم. المعتمد بيدخل التطبيق على إنه نص ديني متراجع. و{a} متعلّم عليهم «محتاج مراجعة ضروري» مش هيتعتمدوا. تكمّل؟',
    'This approves the undecided records ({n}) under your name without opening them. Approved text goes into the app as reviewed religious text. The {a} flagged as needing a close look are left out. Continue?',
  ],
  r_allDone: ['اتعتمد {n}. فاضل {a} محتاجين مراجعة ضروري، و{skipped} ناقصهم الحكم أو المصدر.', '{n} approved. {a} left as needing a close look, {skipped} without a grade or source.'],
  r_uploading: ['بيرفع…', 'Uploading…'],
  r_uploaded: ['اترفع {n} سطر.', 'Uploaded {n} rows.'],
  r_empty: ['لسه مفيش ورقة. ارفع adhkar_review.csv ومعاها triage.tsv لو موجود (تختار الاتنين مع بعض).', 'No sheet yet. Upload adhkar_review.csv, with triage.tsv if you have it (choose both together).'],
  r_how: ['راجع ذكر ذكر واختار القرار. ولما تخلص (أو حتى جزء) دوس «نزّل الملف المتعبي» وابعت الملف. القرارات هنا مش بتوصل للتطبيق إلا بعد استيراد الملف.', 'Decide one record at a time, then download the filled sheet and send it. Nothing reaches the app until that file is imported.'],
  r_done: ['اتقرر {n} من {all}', '{n} of {all} decided'],
  r_approve: ['معتمد', 'Approved'],
  r_needs: ['يحتاج تعديل', 'Needs work'],
  r_reject: ['مرفوض', 'Rejected'],
  r_pending: ['لم يُراجع', 'Not reviewed'],
  r_search: ['ابحث في النص أو المعرّف', 'Search text or id'],
  r_decision: ['القرار', 'Decision'],
  r_allDecisions: ['كل القرارات', 'All decisions'],
  r_level: ['ملاحظة الفرز', 'Triage'],
  r_allLevels: ['كل الملاحظات', 'All triage levels'],
  r_levelA: ['مهم', 'Important'],
  r_levelB: ['للنظر', 'To check'],
  r_levelNone: ['من غير ملاحظة', 'No note'],
  r_sheetRow: ['الصف {n} في الورقة', 'Row {n} of the sheet'],
  r_triage: ['ملاحظة الفرز الآلي', 'Automatic triage note'],
  r_triageNote: ['كتبها ذكاء اصطناعي وممكن تكون غلط. القرار ليك بعد الرجوع للمصدر.', 'Written by AI and may be wrong. Check the source and decide yourself.'],
  r_quranNoGrade: ['الآيات مش محتاجة حكم.', 'Verses need no grade.'],
  r_gradeHint: ['لازم قبل الاعتماد.', 'Required before approval.'],
  r_priorityHint: ['اختياري: رقم، و١ هو الأهم.', 'Optional: a number, 1 is the most important.'],
  r_fixes: ['تعديل (اختياري)', 'Corrections (optional)'],
  r_fixHint: ['سيب الخانة فاضية لو مفيش تعديل. اللي تكتبه هو القيمة الكاملة الجديدة. لتفريغ الفضل أو المعاني أو ما قبل النص اكتب «احذف». انقل من المصدر، مش من الذاكرة.', 'Leave empty for no change. What you type replaces the whole value. Type «احذف» to empty the virtue, meanings or lead-in. Copy from the source, not from memory.'],
  r_copy: ['انسخ الحالي للتعديل', 'Edit the current value'],
  r_note: ['ملاحظات المراجع', 'Reviewer notes'],
  r_saved: ['اتحفظ.', 'Saved.'],
  r_saveOnly: ['احفظ من غير قرار', 'Save without a decision'],
  r_clear: ['امسح القرار', 'Clear the decision'],
  r_unsaved: ['فيه تعديلات ما اتحفظتش. تخرج من غير حفظ؟', 'You have unsaved changes. Leave without saving?'],
  e_review_changed: ['السطر اتغير من جهاز تاني. افتحه من جديد.', 'This row was changed elsewhere. Open it again.'],
  e_review_no_source: ['مينفعش تعتمد من غير تخريج.', 'Cannot approve without a source.'],
  e_review_no_grade: ['مينفعش تعتمد من غير «الحكم» و«من حكم به».', 'Cannot approve without a grade and who gave it.'],
  e_review_quran: ['نص الآيات ما بيتعدلش.', 'Verse text cannot be edited.'],
  e_review_bad_number: ['العدد والأولوية لازم يكونوا رقم من ١ أو أكبر.', 'Count and priority must be a number, 1 or more.'],
  e_review_quote: ['الفضل المقتطع لازم يكون جزء من نص الحديث.', 'The quoted virtue must be part of the hadith.'],
  e_bad_sheet: ['الملف ده مش ورقة مراجعة.', 'This is not a review sheet.'],
  e_bad_row: ['فيه سطر في الورقة مش سليم.', 'A row of the sheet is not valid.'],
  e_bad_decision: ['قرار غير معروف.', 'Unknown decision.'],
  role: ['الصلاحية', 'Role'],
  role_admin: ['مدير', 'Admin'],
  role_reviewer: ['مراجع', 'Reviewer'],
  makeAdmin: ['خليه مدير', 'Make admin'],
  makeReviewer: ['خليه مراجع', 'Make reviewer'],
  a_admin_role: ['غيّر صلاحية', 'changed the role of'],
  r_emptyReviewer: ['لسه مفيش ورقة مراجعة.', 'There is no review sheet yet.'],
  r_howReviewer: ['راجع ذكر ذكر واختار القرار. قرارك بيتحفظ باسمك على طول.', 'Decide one record at a time. Each decision is saved under your name.'],
  e_not_allowed: ['الحاجة دي للمدير بس.', 'Only an admin may do this.'],
  e_bad_role: ['صلاحية غير معروفة.', 'Unknown role.'],
  e_cannot_change_self: ['مينفعش تغيّر صلاحيتك بنفسك.', 'You cannot change your own role.'],
};

export let lang = localStorage.getItem('lang') === 'en' ? 'en' : 'ar';

export function setLang(value) {
  lang = value;
  localStorage.setItem('lang', value);
  applyLang();
}

export function applyLang() {
  document.documentElement.lang = lang;
  document.documentElement.dir = lang === 'ar' ? 'rtl' : 'ltr';
  document.title = t('appName');
}

export function t(key, values = {}) {
  const entry = S[key];
  const text = entry ? entry[lang === 'ar' ? 0 : 1] : key;
  return text.replace(/\{(\w+)\}/g, (_, k) => values[k] ?? '');
}

export function errorText(e) {
  if (e?.code && S[`e_${e.code}`]) return t(`e_${e.code}`);
  return t('e_other', { code: e?.code ?? e?.message ?? '' });
}

export const number = (n) => new Intl.NumberFormat(lang === 'ar' ? 'ar-EG' : 'en').format(n);
export const when = (iso) =>
  new Intl.DateTimeFormat(lang === 'ar' ? 'ar-EG' : 'en-GB', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(iso));
export function size(bytes) {
  const [unit, value] = bytes >= 1e9 ? ['gigabyte', bytes / 1e9] : bytes >= 1e6 ? ['megabyte', bytes / 1e6] : ['kilobyte', bytes / 1e3];
  return new Intl.NumberFormat(lang === 'ar' ? 'ar-EG' : 'en', { style: 'unit', unit, maximumFractionDigits: 1 }).format(value);
}
