// The two stores the app is in.
const PLAY_URL = 'https://play.google.com/store/apps/details?id=app.adhkari.android';
const APPSTORE_URL = 'https://apps.apple.com/app/id6854863574';

// The version of the app. store/render_site.js copies it here from
// pubspec.yaml, so that it is changed in one place.
const VERSION = '2.0.0';

// The code of a wird sent by a friend comes after "#w=", so it never reaches a
// server. Nothing but these characters is accepted.
const WIRD = /^#w=([A-Za-z0-9_-]{1,6000})$/;
// A part of a family khatma comes after "#k=".
const KHATMA = /^#k=([A-Za-z0-9_-]{1,400})$/;

const english = {
  skip: 'Skip to the content',
  appName: 'Adhkari',
  name: 'Adhkari app',
  promise: 'A calm place for your adhkar, with no ads, and it works offline.',
  play: 'Get it on Google Play',
  apple: 'Download on the App Store',
  installTitle: 'How to install it',
  s1t: 'Pick your store',
  s1: 'Android: Google Play. iPhone: the App Store.',
  s2t: 'Install it',
  s2: 'Press “Install” or “Get” on the store page.',
  s3t: 'Open it',
  s3: 'Updates then reach you from the store.',
  featuresTitle: 'What is in it',
  f1t: 'Adhkar with their sources',
  f1: 'Morning, evening, sleep, waking and after-prayer adhkar, each with its source.',
  f2t: 'A picture ready to share',
  f2: 'Choose a look and send a dhikr to someone you love, as a picture or as text.',
  f3t: 'Your own wird',
  f3: 'Put your wird together, and send it to your family to open on their phones.',
  f4t: 'Prayer and qibla',
  f4: 'Prayer times and the qibla, worked out on your phone.',
  f5t: 'Reminders if you want them',
  f5: 'Reminders for adhkar and prayers; turn on only what you like.',
  f6t: 'Easy for every age',
  f6: 'A tasbih counter, help with memorizing and a large-text mode for older people.',
  f7t: 'The Quran and recitations',
  f7: 'The whole Quran with a khatma at your pace, and recitations (they need the internet unless downloaded). New in version 2, on Android first.',
  f8t: 'The adhan and Ramadan',
  f8: 'A full adhan for the prayers you choose, and cards for Ramadan and Friday. New in version 2, on Android first.',
  picturesTitle: 'Inside the app',
  altHome: 'The home screen',
  altSession: 'Reading a dhikr with a counter',
  altLibrary: 'The library of adhkar',
  altPrayer: 'Prayer times',
  capHome: 'Home',
  capSession: 'Reading',
  capLibrary: 'Library',
  capPrayer: 'Prayer times',
  privacyTitle: 'Your privacy',
  privacy: 'No account, no ads and no tracking. The app only keeps anonymous totals: installs, daily opens and what was shared. With the count of an installation and of the daily opening go the version of the app and, broadly, where it came from (Google Play, an APK file, another store, the App Store or TestFlight), and nothing else about your phone; only totals are kept. Your data stays on your phone. Finding your location for prayer times and the qibla is optional, stays on your phone and is not sent to anyone. “Instant news” is on from the start and works only if you allow notifications: Google’s Firebase service (and Apple on an iPhone) then gives your phone a number for notifications, with the technical data needed to deliver them, and you can switch it off on the reminders screen. If you send something to the library with “Add”, we receive the title, the words or picture, the source, and your name if you write it; nothing is published before we check it.',
  sendTitle: 'Do you like the app?',
  sendBody: 'Send this page to someone you love, to download it from here.',
  send: 'Send the app to someone',
  linkCopied: 'The link is copied',
  linkFailed: 'Copy this link:',
  shareText: 'Adhkari app: a calm place for your adhkar, with no ads, and it works offline.',
  tilawaKicker: 'Our other program',
  tilawaTitle: 'Quran reading and memorizing',
  tilawaBody: 'Reading in large text, listening, memorizing and reciting, and tajweed lessons.',
  tilawaOpen: 'Open the recitation program',
  tilawaNote: 'It opens in a new tab and needs the internet.',
  altTilawa: 'The home screen of the recitation program',
  footer: 'This page has no cookies and no tracking.',
  fontLicense: 'Font license',
  wirdTitle: 'Someone sent you a wird',
  wirdFrom: '{name} sent you a wird, and asks: pray for me',
  dhikrFrom: '{name} sent you a dhikr, and asks: pray for me',
  wirdBody: 'Open it in the Adhkari app, or copy its code.',
  open: 'Open in Adhkari',
  androidOnly: 'To open it in the app, open this link on your phone.',
  copy: 'Copy the code',
  copied: 'Copied',
  copyFailed: 'Select the code below and copy it.',
  codeLabel: 'The code of the wird',
  noApp: 'Do not have the app yet?',
  broken: 'This wird link is not complete. Ask whoever sent it to send it again.',
  khatmaTitle: 'Someone sent you a part of a family khatma',
  khatmaFrom: '{name} sent you a part of a family khatma, and asks: pray for me',
  khatmaDoneTitle: 'Someone finished their part of the family khatma',
  khatmaDone: '{name} finished their part of the family khatma',
  khatmaBody: 'Open it in the Adhkari app, or copy its code.',
  khatmaBroken: 'This khatma link is not complete. Ask whoever sent it to send it again.',
};

const $ = (selector) => document.querySelector(selector);
const all = (selector) => document.querySelectorAll(selector);

// The Arabic words are those of the page itself.
const arabic = {
  play: 'حمّله من Google Play',
  apple: 'حمّله من App Store',
  wirdFrom: '{name} بعتلك ورد، وبيقولك ادعيلي',
  dhikrFrom: '{name} بعتلك ذكر، وبيقولك ادعيلي',
  khatmaTitle: 'حد بعتلك جزء في ختمة العيلة',
  khatmaFrom: '{name} بعتلك جزء في ختمة العيلة، وبيقولك ادعيلي',
  khatmaDoneTitle: 'حد خلص جزءه في ختمة العيلة',
  khatmaDone: '{name} خلص جزءه في ختمة العيلة',
  khatmaBody: 'افتحه في تطبيق أذكاري، أو انسخ الكود.',
  khatmaBroken: 'لينك الختمة ده مش كامل. اطلب من اللي بعتهولك يبعته تاني.',
  copied: 'اتنسخ',
  copyFailed: 'حدّد الكود اللي تحت وانسخه.',
  linkCopied: 'اللينك اتنسخ',
  linkFailed: 'انسخ اللينك ده:',
  shareText: 'تطبيق أذكاري: مكان هادي لأذكارك، من غير إعلانات، وشغّال من غير نت.',
};
for (const el of all('[data-t]')) arabic[el.dataset.t] = el.textContent;
for (const el of all('[data-t-alt]')) arabic[el.dataset.tAlt] = el.alt;
for (const el of all('[data-t-label]')) {
  arabic[el.dataset.tLabel] = el.getAttribute('aria-label');
}

let language = 'ar';
const t = (key) => (language === 'ar' ? arabic : english)[key];

// An element with a class and, when given, its text.
function make(tag, className, text) {
  const el = document.createElement(tag);
  el.className = className;
  if (text) el.textContent = text;
  return el;
}

// One of the drawings at the top of the page.
function icon(name) {
  const ns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(ns, 'svg');
  svg.setAttribute('class', 'i');
  svg.setAttribute('aria-hidden', 'true');
  const use = document.createElementNS(ns, 'use');
  use.setAttribute('href', `#i-${name}`);
  svg.append(use);
  return svg;
}

// The official badges of the two stores, drawn in Arabic.
const BADGES = {
  play: ['google-play-ar.png', 215, 83],
  apple: ['app-store-ar.svg', 168, 56],
};
// Beside this script, wherever the page is served from.
const ASSETS = new URL('assets/', document.currentScript.src);

function storeLink(address, key) {
  if (language !== 'ar') {
    const button = make('a', 'button big');
    button.href = address;
    button.append(make('span', '', t(key)));
    return button;
  }
  const [file, width, height] = BADGES[key];
  const link = make('a', `store ${key}`);
  link.href = address;
  const badge = document.createElement('img');
  badge.src = new URL(file, ASSETS).href;
  badge.alt = t(key);
  badge.width = width;
  badge.height = height;
  link.append(badge);
  return link;
}

// The store of the phone that is reading comes first.
function showDownload() {
  const apple = /iPhone|iPad|iPod/i.test(navigator.userAgent);
  const stores = [
    [PLAY_URL, 'play'],
    [APPSTORE_URL, 'apple'],
  ];
  if (apple) stores.reverse();
  for (const box of all('.download')) {
    box.replaceChildren(...stores.map(([address, key]) => storeLink(address, key)));
  }
}

// A name as it may be shown: one line, without control characters.
function clean(bytes) {
  const name = new TextDecoder('utf-8', { fatal: true })
    .decode(bytes)
    .replace(/\s+/g, ' ')
    .replace(/(?![\u200C\u200D])[\p{Cc}\p{Cf}\p{Cs}]/gu, '')
    .trim();
  return [...name].slice(0, 30).join('');
}

function bytesOf(code) {
  return Uint8Array.from(atob(code.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
}

// Who sent a part of a khatma, and whether it says that the part was read, as
// lib/core/khatma_code.dart writes it: "K", a version, the kind, six bytes of
// id, the title and the name, each after its length. Null for anything else.
function khatmaSender(code) {
  try {
    const bytes = bytesOf(code);
    const title = 10 + bytes[9];
    const end = title + 1 + bytes[title];
    // The part, the juz, the day and a checksum close the code.
    if (bytes[0] !== 0x4b || bytes[1] !== 1 || bytes[2] > 1 || !(end <= bytes.length - 10)) return null;
    return { name: clean(bytes.subarray(title + 1, end)), done: bytes[2] === 1 };
  } catch {
    return null;
  }
}

// The name the sender typed, and whether one dhikr came, read from the code as
// lib/core/wird_code.dart writes it: a version, the length of the name, the
// name, then the number of adhkar. Null for anything else.
function sender(code) {
  try {
    const bytes = bytesOf(code);
    const end = 2 + bytes[1];
    // A checksum of four bytes closes the code.
    if (bytes[0] !== 1 || !(end < bytes.length - 4)) return null;
    return { name: clean(bytes.subarray(2, end)), one: bytes[end] === 1 };
  } catch {
    return null;
  }
}

let code = null;

function showWird() {
  const khatma = KHATMA.exec(location.hash);
  const match = khatma || WIRD.exec(location.hash);
  const kind = khatma ? 'khatma' : 'wird';
  code = match ? match[1] : null;
  $('#wird').hidden = !code;
  const ofKhatma = location.hash.startsWith('#k=');
  $('#broken').hidden = !!code || !(ofKhatma || location.hash.startsWith('#w='));
  $('#broken').textContent = t(ofKhatma ? 'khatmaBroken' : 'broken');
  $('#copied').textContent = '';
  $('#code').hidden = true;
  if (!code) return;
  // The name is from anyone: it is only ever set as text.
  let title;
  if (khatma) {
    const who = khatmaSender(code);
    const key = who?.done ? ['khatmaDone', 'khatmaDoneTitle'] : ['khatmaFrom', 'khatmaTitle'];
    title = who?.name ? t(key[0]).replace('{name}', () => who.name) : t(key[1]);
  } else {
    const who = sender(code);
    title = who?.name
      ? t(who.one ? 'dhikrFrom' : 'wirdFrom').replace('{name}', () => who.name)
      : t('wirdTitle');
  }
  $('#wird-title').textContent = title;
  $('#wird-body').textContent = t(khatma ? 'khatmaBody' : 'wirdBody');
  const android = /Android/i.test(navigator.userAgent);
  const apple = /iPhone|iPad|iPod/i.test(navigator.userAgent);
  $('#open').hidden = !android && !apple;
  $('#android-only').hidden = android || apple;
  // Only the checked characters go into the address, and nowhere as markup.
  $('#open').href = apple
    ? `adhkari://${kind}/${code}`
    : `intent://${kind}/${code}#Intent;scheme=adhkari;package=app.adhkari.android;end`;
  $('#code').value = code;
}

$('#copy').addEventListener('click', async () => {
  try {
    await navigator.clipboard.writeText(code);
    $('#copied').textContent = t('copied');
  } catch {
    $('#code').hidden = false;
    $('#code').select();
    $('#copied').textContent = t('copyFailed');
  }
});

$('#language').addEventListener('click', () => {
  language = language === 'ar' ? 'en' : 'ar';
  const root = document.documentElement;
  root.lang = language;
  root.dir = language === 'ar' ? 'rtl' : 'ltr';
  const other = $('#language');
  other.textContent = language === 'ar' ? 'English' : 'العربية';
  other.lang = language === 'ar' ? 'en' : 'ar';
  other.dir = language === 'ar' ? 'ltr' : 'rtl';
  for (const el of all('[data-t]')) el.textContent = t(el.dataset.t);
  for (const el of all('[data-t-alt]')) el.alt = t(el.dataset.tAlt);
  for (const el of all('[data-t-label]')) el.setAttribute('aria-label', t(el.dataset.tLabel));
  document.title = t('name');
  $('#copied').textContent = '';
  $('#shared').textContent = '';
  showWird();
  showDownload();
});

// Sends the address of the page, without the wird that may come after it.
$('#share').addEventListener('click', async () => {
  // WhatsApp keeps the preview of an address for days, so each version has
  // an address of its own. It is the same page.
  const url = `${location.origin}${location.pathname}?v=${VERSION}`;
  $('#shared').textContent = '';
  if (navigator.share) {
    try {
      await navigator.share({ title: t('name'), text: t('shareText'), url });
      return;
    } catch (error) {
      // The person closed the sheet.
      if (error.name === 'AbortError') return;
    }
  }
  try {
    await navigator.clipboard.writeText(url);
    $('#shared').textContent = t('linkCopied');
  } catch {
    $('#shared').textContent = `${t('linkFailed')} ${url}`;
  }
});

addEventListener('hashchange', showWird);
showDownload();
showWird();
