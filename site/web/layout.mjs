// The frame of every page: the head that search engines read, the header, the footer and small parts.
export const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const strip = (html) => html.replace(/<[^>]+>/g, "").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim();
export const icon = (n) => `<svg class="i" aria-hidden="true" focusable="false"><use href="#i-${n}"/></svg>`;
const NAV = [["/prayer-times/", "مواقيت الصلاة"], ["/qibla/", "القبلة"], ["/hijri/", "التاريخ الهجري"], ["/tasbih/", "السبحة"], ["/features/", "المميزات"], ["/faq/", "أسئلة"]];
const FOOT = [["/adhkar/", "الأذكار"], ["/wird/", "وردك الخاص"], ["/memorize/", "حفظ الأذكار"], ["/reminders/", "التذكيرات"], ["/seniors/", "كبار السن"], ["/install/", "طريقة التثبيت"], ["/privacy/", "الخصوصية"], ["/about/", "عن التطبيق"]];
export const PLAY_URL = "https://play.google.com/store/apps/details?id=app.adhkari.android", APPSTORE_URL = "https://apps.apple.com/app/id6854863574";
export const download = (ctx, en = false) => `<div class="download">${en ? `<a class="button big" href="${PLAY_URL}"><span>Get it on Google Play</span></a>
<a class="button big" href="${APPSTORE_URL}"><span>Download on the App Store</span></a>` : `<a class="store play" href="${PLAY_URL}"><img src="/assets/google-play-ar.png" alt="حمّله من Google Play" width="215" height="83"></a>
<a class="store apple" href="${APPSTORE_URL}"><img src="/assets/app-store-ar.svg" alt="حمّله من App Store" width="168" height="56"></a>`}</div>`;
export const faq = (items, title = "أسئلة شائعة") => `<section class="faq" aria-labelledby="faq-title"><h2 id="faq-title">${title}</h2>${items.map(([q, a]) => `<details><summary><h3>${q}</h3></summary><p>${a}</p></details>`).join("")}</section>`;
export const faqData = (items) => ({ "@type": "FAQPage", mainEntity: items.map(([q, a]) => ({ "@type": "Question", name: strip(q), acceptedAnswer: { "@type": "Answer", text: strip(a) } })) });
export const shot = (name, alt, caption = "") => `<figure class="shot"><img src="/assets/${name}.webp" width="540" height="960" loading="lazy" decoding="async" alt="${esc(alt)}">${caption ? `<figcaption>${caption}</figcaption>` : ""}</figure>`;
export const cta = (ctx, title, text) => `<section class="card get"><h2>${title}</h2><p>${text}</p>${download(ctx)}<p class="quiet"><a href="/install/">تثبّته إزاي؟</a></p></section>`;
export const more = (links, title = "كمّل من هنا") => `<nav class="more" aria-labelledby="more-title"><h2 id="more-title">${title}</h2><ul>${links.map(([u, t, d]) => `<li><a href="${u}"><strong>${t}</strong><span>${d}</span></a></li>`).join("")}</ul></nav>`;

export function app(ctx) {
  const o = ctx.origin;
  return { "@type": "MobileApplication", "@id": `${o}/#app`, name: "أذكاري", alternateName: ["تطبيق أذكاري", "Adhkari"], url: `${o}/`, operatingSystem: "Android 7.0+, iOS 15+", applicationCategory: "LifestyleApplication", softwareVersion: ctx.version, downloadUrl: [PLAY_URL, APPSTORE_URL], installUrl: `${o}/install/`, inLanguage: ["ar", "en"], isAccessibleForFree: true, offers: { "@type": "Offer", price: "0", priceCurrency: "EGP" }, image: `${o}/assets/icon-512.png`,
    screenshot: ["home", "library", "prayer", "tasbih"].map((n) => `${o}/assets/${n}.webp`),
    description: "تطبيق مجاني للأذكار والقرآن ومواقيت الصلاة والقبلة والسبحة، من غير إعلانات ولا تتبّع، والأذكار والمواقيت والقبلة فيه شغالة من غير إنترنت. القرآن والتلاوات والأذان والختمة من الإصدار 2، على أندرويد الأول. نصوصه لسه ما راجعهاش مراجع مؤهل.",
    featureList: ["أذكار الصباح والمساء والنوم والاستيقاظ وبعد الصلاة مع المصدر", "مواقيت الصلاة على الموبايل من غير إنترنت", "اتجاه القبلة", "سبحة إلكترونية", "وضع حفظ الأذكار بمراجعة متباعدة", "ورد خاص يتبعت للأهل", "تذكيرات اختيارية", "ويدجت للشاشة الرئيسية", "وضع كبار السن", "المصحف كامل مع التفسير الميسر (الإصدار 2، أندرويد أولًا)", "تلاوات القرآن بالنت أو بعد تنزيلها (الإصدار 2)", "أذان كامل وقت الصلاة (الإصدار 2)", "خطة ختمة وختمة عيلة (الإصدار 2)", "رمضان والجمعة (الإصدار 2)"] };
}

/** p: { path, title, description, h1, body, crumbs: [[url, name]], data: [], lang, noindex, script, alternates, image } */
export function page(ctx, p) {
  const o = ctx.origin, url = o + p.path, en = p.lang === "en", crumbs = p.crumbs ?? [];
  const graph = [{ "@type": "WebSite", "@id": `${o}/#site`, url: `${o}/`, name: "أذكاري", alternateName: ["تطبيق أذكاري", "Adhkari"], inLanguage: ["ar", "en"] },
    { "@type": "WebPage", "@id": `${url}#page`, url, name: p.title, description: p.description, inLanguage: en ? "en" : "ar", isPartOf: { "@id": `${o}/#site` }, about: { "@id": `${o}/#app` }, ...(p.modified && { dateModified: p.modified }) },
    ...(p.path === "/" || en ? [app(ctx)] : [{ "@type": "MobileApplication", "@id": `${o}/#app`, name: "أذكاري", url: `${o}/`, operatingSystem: "Android 7.0+, iOS 15+", applicationCategory: "LifestyleApplication", offers: { "@type": "Offer", price: "0", priceCurrency: "EGP" } }]),
    ...(crumbs.length ? [{ "@type": "BreadcrumbList", itemListElement: [["/", "أذكاري"], ...crumbs, [p.path, p.crumb]].map(([u, name], i) => ({ "@type": "ListItem", position: i + 1, name, item: o + u })) }] : p.crumb ? [{ "@type": "BreadcrumbList", itemListElement: [["/", "أذكاري"], [p.path, p.crumb]].map(([u, name], i) => ({ "@type": "ListItem", position: i + 1, name, item: o + u })) }] : []),
    ...(p.data ?? [])];
  const used = new Set(["moon", "sun", ...[...p.body.matchAll(/#i-([a-z]+)/g)].map((m) => m[1])].concat(p.script === "home" ? ["download"] : []));
  const image = `${o}/${p.image ?? "preview-book.png"}`;
  return `<!doctype html>
<html lang="${en ? "en" : "ar"}" dir="${en ? "ltr" : "rtl"}" data-version="${ctx.version}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(p.title)}</title>
<meta name="description" content="${esc(p.description)}">
<meta name="robots" content="${p.noindex ? "noindex" : "index, follow, max-image-preview:large, max-snippet:-1"}">
${p.noindex ? "" : `<link rel="canonical" href="${url}">`}
${(p.alternates ?? []).map(([l, u]) => `<link rel="alternate" hreflang="${l}" href="${o}${u}">`).join("\n")}
<meta name="theme-color" content="#F7F3EB">
<script src="/theme.js?h=${ctx.hash}"></script>
${[ctx.verify.google].flat().filter(Boolean).map((c) => `<meta name="google-site-verification" content="${esc(c)}">`).join("\n")}${ctx.verify.bing ? `<meta name="msvalidate.01" content="${esc(ctx.verify.bing)}">` : ""}
<meta property="og:type" content="website">
<meta property="og:locale" content="${en ? "en_US" : "ar_EG"}">
<meta property="og:site_name" content="تطبيق أذكاري">
<meta property="og:url" content="${url}">
<meta property="og:title" content="${esc(p.title)}">
<meta property="og:description" content="${esc(p.description)}">
<meta property="og:image" content="${image}">
<meta property="og:image:type" content="image/png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="تطبيق أذكاري">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="/assets/icon.svg" type="image/svg+xml">
<link rel="icon" href="/assets/icon-192.png" type="image/png" sizes="192x192">
<link rel="apple-touch-icon" href="/assets/apple-touch-icon.png">
<link rel="manifest" href="/site.webmanifest">
<link rel="preload" href="/assets/IBMPlexSansArabic-Regular.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/style.css?h=${ctx.hash}">
<script type="application/ld+json">${JSON.stringify({ "@context": "https://schema.org", "@graph": graph }).replaceAll("<", "\\u003c")}</script>
</head>
<body>
<!-- The icons are from Phosphor (MIT). -->
<svg class="sprite" aria-hidden="true" focusable="false">${[...used].map((n) => ctx.symbols[n]).join("")}</svg>
<a class="skip" href="#main">${en ? "Skip to the content" : "روح للمحتوى"}</a>
<header>
  <a class="brand" href="${en ? "/en/" : "/"}"><img src="/assets/icon.svg" alt="" width="36" height="36"><span>${en ? "Adhkari" : "أذكاري"}</span></a>
  ${en ? "" : `<nav class="links" aria-label="الصفحات">${NAV.map(([u, t]) => `<a href="${u}"${u === p.path ? ' aria-current="page"' : p.path.startsWith(u) ? ' class="in"' : ""}>${t}</a>`).join("")}</nav>`}
  <div class="tools"><button type="button" id="theme" aria-pressed="false" aria-label="${en ? "Dark mode" : "الوضع الداكن"}" title="${en ? "Dark mode" : "الوضع الداكن"}">${icon("moon")}${icon("sun")}</button>
  ${en ? '<a id="language" href="/" lang="ar" dir="rtl" hreflang="ar">العربية</a>' : '<a id="language" href="/en/" lang="en" dir="ltr" hreflang="en">English</a>'}</div>
</header>
<main id="main"${p.script === "home" ? "" : ' class="page"'}>
${p.crumb ? `<nav class="crumbs" aria-label="مكانك في الموقع"><a href="/">أذكاري</a>${crumbs.map(([u, t]) => `<span aria-hidden="true">‹</span><a href="${u}">${t}</a>`).join("")}<span aria-hidden="true">‹</span><span aria-current="page">${p.crumb}</span></nav>` : ""}
${p.h1 ? `<div class="top"><h1>${p.h1}</h1>${p.lead ? `<p class="lead">${p.lead}</p>` : ""}</div>` : ""}
${p.body}
</main>
<footer>
  ${en ? "" : `<nav class="foot" aria-label="كل الصفحات">${[...NAV, ...FOOT].map(([u, t]) => `<a href="${u}">${t}</a>`).join("")}</nav>`}
  <p>${en ? "This page has no cookies and no tracking." : "الموقع ده من غير كوكيز ولا تتبّع."}</p>
  <p><a href="/assets/OFL-ibmplexsansarabic.txt">${en ? "Font license" : "رخصة الخط"}</a></p>
</footer>
${p.script ? `<script src="/${p.script === "home" ? "app" : p.script}.js?h=${ctx.hash}" defer></script>` : ""}
</body>
</html>
`;
}
