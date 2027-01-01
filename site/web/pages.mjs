// The words of the pages. Rules: no religious text at all (see CLAUDE.md), nothing that the app does not do, no invented numbers.
import { cta, download, faq, faqData, icon, more, page, shot } from "./layout.mjs";
import { PRAYERS, addDays, clock, hijri, iso, longDate, monthName, places, qibla, shortDate, timesOn, today, weekday } from "./times.mjs";

const label = (p) => (p.capital === p.ar ? p.ar : `${p.capital} (${p.ar})`);
const title = (p) => (p.capital === p.ar ? p.ar : p.capital);
const at = (d) => { const c = clock(d); return `${c.text} ${c.half}`; };
const cell = (d) => { const c = clock(d); return `<time datetime="${c.hm}">${c.text}</time>`; };
const METHOD = "محسوبة بطريقة الهيئة المصرية العامة للمساحة: الفجر لما الشمس تكون 19.5 درجة تحت الأفق، والعشاء عند 17.5 درجة، والعصر على رأي الجمهور";
const RELATED = {
  times: ["/prayer-times/", "مواقيت الصلاة في مصر", "كل المحافظات، ومواقيت النهارده وثلاثين يوم قدام."],
  qibla: ["/qibla/", "اتجاه القبلة", "الدرجة من الشمال لكل محافظة، وإزاي تتأكد منها."],
  hijri: ["/hijri/", "التاريخ الهجري اليوم", "ومحوّل من ميلادي لهجري."],
  tasbih: ["/tasbih/", "سبحة إلكترونية", "عدّ من المتصفح على طول، والعدد بيفضل محفوظ."],
  adhkar: ["/adhkar/", "الأذكار في التطبيق", "الأقسام والمصادر، وطريقة القراءة والعد."],
  wird: ["/wird/", "وردك الخاص", "اجمعه ورتّبه وابعته لأهلك."],
  memorize: ["/memorize/", "حفظ الأذكار", "إخفاء تدريجي ومراجعة متباعدة."],
  reminders: ["/reminders/", "التذكيرات والويدجت", "اللي تختاره بس، ومن غير إزعاج."],
  seniors: ["/seniors/", "وضع كبار السن", "خط أكبر وأزرار أكبر."],
  install: ["/install/", "طريقة التثبيت", "من Google Play أو App Store."],
  privacy: ["/privacy/", "الخصوصية", "إيه اللي بيتحفظ، وفين."],
  faq: ["/faq/", "أسئلة شائعة", "إجابات قصيرة ومباشرة."],
};
const rel = (...k) => more(k.map((x) => RELATED[x]));

/* ---------- prayer times ---------- */
function hub(ctx, day) {
  const all = places.map((p) => [p, timesOn(p, day)]), cairo = all[0][1], h = hijri(day);
  const items = [
    ["المواقيت دي محسوبة إزاي؟", `${METHOD}. الحساب لعاصمة كل محافظة، وممكن يفرق دقايق عن مسجدك.`],
    ["ليه المواقيت بتختلف من محافظة للتانية؟", "لأن الشمس بتشرق وتغرب في وقت مختلف حسب مكانك على الخريطة. كل ما تروح شرق، الشروق والغروب بيبقوا بدري."],
    ["بتراعي التوقيت الصيفي؟", "أيوه، المواعيد معروضة بتوقيت مصر الفعلي في كل يوم، صيفي أو شتوي."],
    ["ينفع أشوف المواقيت من غير نت؟", 'أيوه من <a href="/">تطبيق أذكاري</a> على أندرويد وآيفون: بيحسبها على الموبايل نفسه لمدينتك في مصر أو برّه.'],
  ];
  return page(ctx, { path: "/prayer-times/", crumb: "مواقيت الصلاة", modified: iso(day),
    title: `مواقيت الصلاة اليوم في مصر، كل المحافظات | أذكاري`,
    description: `مواقيت الصلاة ${longDate(day)} في 27 محافظة. القاهرة: الفجر ${at(cairo.fajr)}، الظهر ${at(cairo.dhuhr)}، العصر ${at(cairo.asr)}، المغرب ${at(cairo.maghrib)}، العشاء ${at(cairo.isha)}.`,
    h1: "مواقيت الصلاة اليوم في مصر", lead: `${longDate(day)}، الموافق ${h.text}. اختار محافظتك علشان تشوف باقي الشهر واتجاه القبلة.`,
    body: `<section aria-label="المواقيت"><div class="scroll" tabindex="0" role="region" aria-label="جدول مواقيت المحافظات"><table class="times wide slim"><caption>المواقيت بتوقيت مصر، لعاصمة كل محافظة</caption><thead><tr><th scope="col">المحافظة</th>${PRAYERS.map(([, n]) => `<th scope="col">${n}</th>`).join("")}</tr></thead><tbody>${all.map(([p, t]) => `<tr><th scope="row"><a href="/prayer-times/${p.slug}/">${p.ar}</a></th>${PRAYERS.map(([k]) => `<td>${cell(t[k])}</td>`).join("")}</tr>`).join("")}</tbody></table></div></section>
${cta(ctx, "المواقيت على موبايلك من غير نت", "تطبيق أذكاري بيحسبها لمدينتك، ومعاها عد تنازلي للصلاة الجاية وتنبيه لو حبيت.")}
${faq(items)}${rel("qibla", "hijri", "reminders")}`, data: [faqData(items)] });
}

function city(ctx, day, p) {
  const t = timesOn(p, day), c = PRAYERS.map(([k, n]) => [k, n, clock(t[k])]), h = hijri(day), q = qibla(p), name = title(p), full = p.capital === p.ar ? `${p.ar}` : `${p.capital}، محافظة ${p.ar}`;
  const cairo = timesOn(places[0], day), diff = clock(t.maghrib).minutes - clock(cairo.maghrib).minutes, mins = (n) => (n === 1 ? "دقيقة واحدة" : n === 2 ? "دقيقتين" : n <= 10 ? `${n} دقايق` : `${n} دقيقة`);
  const against = p === places[0] ? "" : diff === 0 ? `المغرب في ${name} النهارده في نفس دقيقة القاهرة.` : `المغرب في ${name} النهارده ${diff < 0 ? "قبل" : "بعد"} القاهرة بـ${mins(Math.abs(diff))}.`;
  const days = Array.from({ length: 30 }, (_, i) => addDays(day, i)), tomorrow = timesOn(p, days[1]);
  const items = [
    [`الفجر إمتى النهارده في ${name}؟`, `أذان الفجر في ${name} النهارده الساعة ${at(t.fajr)}، والشروق ${at(t.sunrise)}. بكرة الفجر الساعة ${at(tomorrow.fajr)}.`],
    [`المغرب الساعة كام في ${name}؟`, `المغرب النهارده في ${name} الساعة ${at(t.maghrib)}، والعشاء ${at(t.isha)}. ${against}`.trim()],
    [`اتجاه القبلة في ${name} كام درجة؟`, `حوالي ${q.bearing} درجة من الشمال مع عقارب الساعة. <a href="/qibla/">إزاي تحدّدها؟</a>`],
    ["المواقيت دي دقيقة؟", `${METHOD}، من وسط مدينة ${p.capital}. ممكن تفرق دقايق في باقي المحافظة أو عن تقويم مسجدك، فقارنها بيه.`],
  ];
  return page(ctx, { path: `/prayer-times/${p.slug}/`, crumbs: [["/prayer-times/", "مواقيت الصلاة"]], crumb: p.ar, modified: iso(day), script: "times",
    title: `مواقيت الصلاة اليوم في ${label(p)} | أذكاري`,
    description: `مواعيد الصلاة في ${full} ${longDate(day)}: ${c.map(([, n, x]) => `${n} ${x.text} ${x.half}`).join("، ")}. وجدول 30 يوم.`,
    h1: `مواقيت الصلاة اليوم في ${name}`, lead: `${p.capital === p.ar ? "" : `محافظة ${p.ar}. `}${longDate(day)}، الموافق ${h.text}.`,
    body: `<section id="now" class="card now" data-day="${iso(day)}" data-fajr="${clock(tomorrow.fajr).minutes}" hidden><span class="quiet">الصلاة الجاية</span><strong data-name></strong><span data-left></span></section>
<section aria-label="مواقيت النهارده"><table class="times day"><caption>بتوقيت مصر</caption><tbody>${c.map(([k, n, x]) => `<tr data-prayer="${k}" data-name="${n}" data-at="${x.minutes}"><th scope="row">${n}</th><td><time datetime="${x.hm}">${x.text} ${x.half}</time></td></tr>`).join("")}</tbody></table></section>
<ul class="facts"><li><strong><bdi dir="ltr">${q.bearing}°</bdi> من الشمال</strong>اتجاه القبلة من ${p.capital}، مع عقارب الساعة. المسافة لمكة حوالي ${q.km} كم.</li><li><strong>${h.text}</strong>حسب تقويم أم القرى، وممكن يفرق يوم عن الرؤية في مصر.</li></ul>
<section><h2 id="month">مواقيت ${name} في 30 يوم</h2><div class="scroll" tabindex="0" role="region" aria-labelledby="month"><table class="times wide slim"><caption>من ${shortDate(day)} لحد ${shortDate(days[29])}</caption><thead><tr><th scope="col">اليوم</th>${PRAYERS.map(([, n]) => `<th scope="col">${n}</th>`).join("")}</tr></thead><tbody>${days.map((d) => { const x = timesOn(p, d); return `<tr><th scope="row">${weekday(d)}<small>${shortDate(d)}</small></th>${PRAYERS.map(([k]) => `<td>${clock(x[k]).text}</td>`).join("")}</tr>`; }).join("")}</tbody></table></div>${against ? `<p class="quiet">${against}</p>` : ""}</section>
${cta(ctx, `مواقيت ${name} على موبايلك`, "تطبيق أذكاري بيحسبها من غير نت، ويفكّرك قبل كل صلاة أو في ميعادها لو حبيت.")}
${faq(items)}
<nav aria-labelledby="others"><h2 id="others">باقي المحافظات</h2><div class="places">${places.filter((x) => x !== p).map((x) => `<a href="/prayer-times/${x.slug}/">${x.ar}</a>`).join("")}</div></nav>`, data: [faqData(items)] });
}

/* ---------- qibla, hijri, tasbih ---------- */
function qiblaPage(ctx) {
  const cairo = qibla(places[0]);
  const items = [
    ["اتجاه القبلة في مصر كام درجة؟", `من القاهرة حوالي ${cairo.bearing} درجة من الشمال مع عقارب الساعة، يعني ناحية الجنوب الشرقي. بيختلف من محافظة للتانية، والجدول فوق فيه كل محافظة.`],
    ["ليه البوصلة بتطلع اتجاه غلط؟", "غالبًا فيه معدن أو مغناطيس قريب: جراب فيه مغناطيس، أو عربية، أو ترابيزة حديد. ابعد عنه وحرّك الموبايل في الهوا على شكل رقم 8."],
    ["ينفع أحدد القبلة من غير نت؟", "أيوه، تطبيق أذكاري بيحسب الاتجاه على الموبايل نفسه من مدينتك أو من مكانك، من غير نت."],
    ["موبايلي مفيهوش بوصلة، أعمل إيه؟", "التطبيق بيوريك الدرجة من الشمال على رسم ثابت، وبيقولك القبلة على يمين الشمس ولا على شمالها وقت ما الشمس تكون نافعة لده."],
  ];
  return page(ctx, { path: "/qibla/", crumb: "القبلة", title: "اتجاه القبلة في مصر بالدرجات لكل محافظة | أذكاري",
    description: `اتجاه القبلة من القاهرة حوالي ${cairo.bearing} درجة من الشمال. جدول بالدرجات لـ27 محافظة، وإزاي تستخدم بوصلة الموبايل وتتأكد من الاتجاه.`,
    h1: "اتجاه القبلة في مصر", lead: `من القاهرة، القبلة على حوالي ${cairo.bearing} درجة من الشمال مع عقارب الساعة. دوّر على محافظتك في الجدول.`,
    body: `<section aria-label="الاتجاه"><div class="scroll" tabindex="0" role="region" aria-label="جدول اتجاه القبلة"><table class="times wide"><caption>من وسط عاصمة كل محافظة، من الشمال الحقيقي مع عقارب الساعة</caption><thead><tr><th scope="col">المحافظة</th><th scope="col">المدينة</th><th scope="col">اتجاه القبلة</th><th scope="col">المسافة لمكة</th></tr></thead><tbody>${places.map((p) => { const q = qibla(p); return `<tr><th scope="row"><a href="/prayer-times/${p.slug}/">${p.ar}</a></th><td>${p.capital}</td><td><bdi dir="ltr">${q.bearing}°</bdi></td><td>${q.km} كم</td></tr>`; }).join("")}</tbody></table></div></section>
<section class="prose"><h2>تحدّد القبلة بالموبايل إزاي؟</h2><ol><li>امسك الموبايل مفرود، وبعيد عن المعادن والمغناطيس.</li><li>لو القراءة مش ثابتة، حرّكه في الهوا على شكل رقم 8.</li><li>لف بالراحة لحد ما توصل للدرجة بتاعة محافظتك.</li></ol><p>بوصلة الموبايل نفسها ممكن تغلط كام درجة، فلو قريب من مسجد، اتبع اتجاهه.</p></section>
${cta(ctx, "بوصلة القبلة في تطبيق أذكاري", "بيوجّهك ناحية القبلة خطوة بخطوة، وبيقولك لو فيه معدن بيلخبط البوصلة.")}
${faq(items)}${rel("times", "hijri", "tasbih")}`, data: [faqData(items)] });
}

function hijriPage(ctx, day) {
  const h = hijri(day), rows = [];
  for (let d = addDays(day, 1), seen = h.m; rows.length < 12; d = addDays(d, 1)) { const x = hijri(d); if (x.m !== seen) { rows.push([x, d]); seen = x.m; d = addDays(d, 27); } }
  const items = [
    ["التاريخ الهجري النهارده كام؟", `النهارده ${longDate(day)}، الموافق ${h.text} حسب تقويم أم القرى.`],
    ["ليه التاريخ بيفرق يوم؟", "لأن بداية الشهر في كل بلد بتتعلن حسب الرؤية فيها، والتقويم هنا محسوب من قبلها. في مصر، الإعلان الرسمي هو المرجع."],
    ["ينفع أظبط الفرق ده في التطبيق؟", "أيوه، تطبيق أذكاري بيخليك تعدّل التاريخ الهجري يوم أو يومين."],
  ];
  return page(ctx, { path: "/hijri/", crumb: "التاريخ الهجري", modified: iso(day), script: "hijri", title: `التاريخ الهجري اليوم: ${h.text} | أذكاري`,
    description: `التاريخ الهجري اليوم ${h.text}، الموافق ${longDate(day)}. محوّل من ميلادي لهجري، وبدايات الشهور الهجرية الجاية.`,
    h1: "التاريخ الهجري اليوم", lead: `<strong>${h.text}</strong>، الموافق ${longDate(day)}.`,
    body: `<section class="card"><h2>حوّل من ميلادي لهجري</h2><div class="field"><label for="day">التاريخ الميلادي</label><input type="date" id="day" min="1900-01-01" max="2076-12-31" value="${iso(day)}"></div><p id="result" role="status">${h.text}</p></section>
<section><h2 id="months">بداية الشهور الهجرية الجاية</h2><div class="scroll" tabindex="0" role="region" aria-labelledby="months"><table class="times wide"><caption>حسب تقويم أم القرى، والموعد الفعلي في مصر بالرؤية</caption><thead><tr><th scope="col">الشهر</th><th scope="col">أول يوم فيه</th></tr></thead><tbody>${rows.map(([x, d]) => `<tr><th scope="row">${x.name} ${x.y} هـ</th><td>${longDate(d)}</td></tr>`).join("")}</tbody></table></div></section>
${cta(ctx, "التاريخ الهجري على موبايلك", "بيظهر على الشاشة الرئيسية لتطبيق أذكاري جنب مواقيت الصلاة.")}
${faq(items)}${rel("times", "qibla", "tasbih")}`, data: [faqData(items)] });
}

function tasbihPage(ctx) {
  const items = [
    ["العدد بيضيع لو قفلت الصفحة؟", "لأ، بيتحفظ في المتصفح على جهازك، ومش بيتبعت لأي حد."],
    ["ينفع أحدد هدف؟", "أيوه، اكتب الرقم اللي تحبه في خانة الهدف. ولو سبتها فاضية بيعد من غير هدف."],
    ["إيه الفرق بينها وبين سبحة التطبيق؟", "سبحة التطبيق شغالة من غير نت، وفيها سجل باللي سبّحته واختيارات جاهزة من أذكار التطبيق."],
  ];
  return page(ctx, { path: "/tasbih/", crumb: "السبحة", script: "tasbih", title: "سبحة إلكترونية أونلاين بعداد وهدف | أذكاري",
    description: "سبحة إلكترونية مجانية من المتصفح: دوس وعدّ، حدّد هدف، وتراجع لو غلطت. العدد بيفضل محفوظ على جهازك، ومن غير إعلانات.",
    h1: "سبحة إلكترونية", lead: "دوس على الدايرة مع كل تسبيحة. العدد بيتحفظ على جهازك لوحده.",
    body: `<section class="counter" aria-label="العداد"><button type="button" id="tap" disabled><span id="count">0</span><span>سبّح</span></button><p id="of" role="status"></p><div class="row"><button type="button" class="button secondary" id="undo" disabled>تراجع</button><button type="button" class="button secondary" id="reset" disabled>ابدأ من جديد</button></div><div class="field"><label for="target">الهدف (اختياري)</label><input id="target" type="number" inputmode="numeric" min="1" max="999999"></div><noscript><p>السبحة محتاجة JavaScript يكون شغال في المتصفح.</p></noscript></section>
<div class="split"><section class="prose"><h2>سبحة التطبيق</h2><p>في تطبيق أذكاري السبحة شغالة من غير نت، وباهتزاز خفيف مع كل عدّة.</p><ul><li>هدف تحدده انت، أو من غير هدف.</li><li>اختيارات جاهزة من أذكار التطبيق نفسه.</li><li>سجل باللي سبّحته، ومجموع كل يوم.</li><li>تراجع لو دست بالغلط.</li></ul></section>${shot("tasbih", "شاشة السبحة في تطبيق أذكاري وفي نصها العداد")}</div>
${cta(ctx, "خد السبحة معاك", "تطبيق أذكاري مجاني ومن غير إعلانات.")}
${faq(items)}${rel("adhkar", "times", "wird")}`, data: [faqData(items), { "@type": "WebApplication", name: "سبحة إلكترونية", url: `${ctx.origin}/tasbih/`, applicationCategory: "LifestyleApplication", operatingSystem: "Any", inLanguage: "ar", offers: { "@type": "Offer", price: "0", priceCurrency: "EGP" } }] });
}

/* ---------- the app ---------- */
const feature = (ctx, f) => page(ctx, { path: f.path, crumbs: [["/features/", "المميزات"]], crumb: f.crumb, title: `${f.title} | أذكاري`, description: f.description, h1: f.h1, lead: f.lead,
  body: `<div class="split"><section class="prose">${f.prose}</section>${shot(f.shot, f.alt)}</div>${cta(ctx, f.cta[0], f.cta[1])}${faq(f.faq)}${rel(...f.rel)}`, data: [faqData(f.faq)] });

const FEATURES = [
  { path: "/adhkar/", crumb: "الأذكار", title: "أذكار الصباح والمساء والنوم بمصدرها، من غير نت", shot: "library", alt: "مكتبة الأذكار في التطبيق بأقسامها",
    description: "تطبيق أذكاري فيه أذكار الصباح والمساء والنوم والاستيقاظ وبعد الصلاة، ومع كل ذكر مصدره. عداد وتراجع وحفظ لمكانك، ومن غير نت ولا إعلانات.",
    h1: "أذكار الصباح والمساء والنوم، ومع كل ذكر مصدره", lead: "افتح التطبيق تلاقي ورد الوقت الحالي قدامك: أول النهار أذكار الصباح، وآخره أذكار المساء. دوس «ابدأ» وعدّ.",
    prose: `<h2>الأقسام</h2><ul><li>أذكار الصباح، والمساء، والنوم، والاستيقاظ، وبعد الصلاة.</li><li>أبواب للمواقف: السفر، والطعام والصيام، والدخول والخروج، والأذان والوضوء، والمرض، والكرب والهم، والحج والعمرة وغيرها.</li><li>أدعية من القرآن، وأحاديث قصيرة.</li></ul><h2>القراءة والعد</h2><ul><li>ذكر واحد في الشاشة بخط كبير تختار حجمه.</li><li>مساحة عدّ كبيرة في متناول إبهامك، مع تراجع وتخطٍّ.</li><li>مكانك بيتحفظ مع كل عدّة، حتى لو التطبيق اتقفل فجأة.</li><li>بحث ومفضلة، ومشاركة الذكر صورة أو نص.</li></ul><h2>النصوص جاية منين؟</h2><p>الآيات من <a href="https://tanzil.net" rel="noopener">مشروع تنزيل</a>، وأذكار الصباح والمساء من قاعدة بيانات Seen-Arabic المفتوحة، والأحاديث من <a href="https://hadeethenc.com/ar" rel="noopener">موسوعة الأحاديث النبوية</a>. النصوص منقولة زي ما هي، وزر التوثيق جنب كل ذكر بيوريك مصدره.</p><p><strong>مهم:</strong> لسه مفيش مراجع مؤهل راجع نصوصها. لو لقيت حاجة محتاجة مراجعة، فيه زر «بلّغ عن خطأ» جوه التطبيق.</p>`,
    cta: ["ابدأ وردك النهارده", "نزّل التطبيق، وأول ما يفتح هتلاقي ورد الوقت الحالي."],
    faq: [["ليه مش بتعرضوا نصوص الأذكار على الموقع؟", "لأن مراجعة النصوص من شخص مؤهل لسه ما خلصتش، ومش عايزين ننشرها للناس كلها قبل كده."], ["إمتى بيبدأ وقت الصباح والمساء في التطبيق؟", "لو اخترت مدينتك، الصباح بيبدأ مع الفجر والمساء مع العصر. ومن غيرها فيه أوقات تقدر تغيّرها من الإعدادات."], ["الأذكار محتاجة نت؟", "لأ، كلها جوه التطبيق."]], rel: ["wird", "memorize", "reminders"] },
  { path: "/wird/", crumb: "وردك الخاص", title: "اعمل ورد أذكار خاص بيك وابعته لأهلك", shot: "home", alt: "الشاشة الرئيسية وفيها ورد الوقت الحالي",
    description: "اجمع الأذكار اللي بتحبها في ورد واحد، رتّبها وحدّد عدد المرات، وابعته لأهلك برسالة أو QR يفتحوه جاهز في تطبيق أذكاري.",
    h1: "وردك على مزاجك", lead: "اختار الأذكار اللي بتحبها من المكتبة، رتّبها، وابعت الورد لأهلك يفتحوه عندهم بنفس الترتيب.",
    prose: `<h2>تعمله إزاي؟</h2><ol><li>افتح «وردي» من صفحة الأذكار.</li><li>ضيف الأذكار اللي عايزها من المكتبة.</li><li>رتّبها، وحدّد عدد المرات.</li><li>دوس «ابدأ» زي أي ورد تاني.</li></ol><h2>تبعته لأهلك إزاي؟</h2><ul><li><strong>رسالة:</strong> فيها كود الورد، يفتح في التطبيق عندهم بنفس الترتيب والعدد.</li><li><strong>QR:</strong> يصوّروه بالكاميرا وهما جنبك.</li><li><strong>صور أو نص:</strong> يقروه من غير ما يكون عندهم التطبيق.</li></ul><p>الرسالة نفسها مفيهاش نص الأذكار: فيها الاسم والاختيارات وعدد المرات بس، وتطبيقهم بيعرض النص من عنده. واللينك مش بيبعت كود الورد لأي سيرفر.</p>`,
    cta: ["اعمل أول ورد ليك", "وابعته لحد بتحبه في رسالة واحدة."],
    faq: [["ينفع أكتب ذكر من عندي؟", "لأ، الورد بيتبني من أذكار التطبيق بس، علشان كل نص يفضل معاه مصدره."], ["اللي هبعتله لازم يكون عنده التطبيق؟", "علشان يفتحه كورد ويعدّ عليه، أيوه. ومن غير التطبيق ابعته صور أو نص."], ["لو وصلني ورد، وردي الحالي بيروح؟", "التطبيق بيقولك الأول إنه هيستبدله، وتقدر ترجع وردك القديم بعدها."]], rel: ["adhkar", "memorize", "install"] },
  { path: "/memorize/", crumb: "حفظ الأذكار", title: "حفظ الأذكار بسهولة: إخفاء تدريجي ومراجعة متباعدة", shot: "memorize", alt: "وضع الحفظ وفيه كلمات مخفية ومستويات الإخفاء",
    description: "وضع الحفظ في تطبيق أذكاري بيخفي كلمات الذكر بالتدريج، ويفكّرك تراجعه بعد 1 و3 و7 و14 و30 يوم. مجاني ومن غير نت.",
    h1: "احفظ الأذكار بدل ما تقراها من الشاشة", lead: "الكلمات بتختفي بالتدريج وانت بتفتكرها، والتطبيق يفكّرك تراجع في الوقت المناسب.",
    prose: `<h2>أربع مستويات</h2><ol><li>النص كامل.</li><li>ربع الكلمات مخفي.</li><li>نص الكلمات مخفي.</li><li>أول كلمة بس.</li></ol><p>وقفت عند كلمة؟ دوس على المكان الفاضي تظهر.</p><h2>المراجعة المتباعدة</h2><p>بعد كل مرة بتقول كان «سهل» ولا «محتاج مراجعة». السهل بيرجعلك على فترات أطول كل مرة: بعد يوم، وبعدها 3 أيام، ثم 7، ثم 14، ثم 30 يوم. الفكرة إنك تراجع قبل ما تنسى، مش كل يوم.</p><h2>تبدأ منين؟</h2><p>افتح أي ذكر من الأذكار ودوس على زر الحفظ. ابدأ بذكر قصير واحد، وزوّد لما تثبت.</p>`,
    cta: ["ابدأ بذكر واحد", "نزّل التطبيق واختار أول ذكر تحفظه."],
    faq: [["ينفع الأطفال يستخدموه؟", "أيوه، التطبيق مناسب لكل الأعمار، ومن غير إعلانات ولا حساب."], ["بيفكّرني بالمراجعة؟", "لو شغّلت التذكير ده، بيوصلك إشعار لما يكون فيه مراجعة في ميعادها."], ["فيه تسميع بالصوت؟", "لأ، التطبيق ما بيسمعكش ولا بيصححلك. في حفظ القرآن تقدر تسمع الآيات بصوت قارئ وتردّد وراه، وحفظ الأذكار بالقراءة وإخفاء الكلمات."]], rel: ["adhkar", "wird", "seniors"] },
  { path: "/reminders/", crumb: "التذكيرات", title: "تذكير بأذكار الصباح والمساء وتنبيه للصلاة", shot: "prayer", alt: "شاشة الصلاة وجنب كل صلاة زر التنبيه",
    description: "تذكير بأذكار الصباح والمساء والنوم، وتنبيه قبل الصلاة أو في ميعادها، وويدجت للشاشة الرئيسية. تشغّل اللي تحبه بس في تطبيق أذكاري.",
    h1: "تذكيرات تختارها انت", lead: "كلها مقفولة لحد ما تشغّلها. ولو خلصت وردك، تذكيره مش بيوصلك.",
    prose: `<h2>تقدر تشغّل إيه؟</h2><ul><li>تذكير لأذكار الصباح والمساء والنوم، في وقت ثابت أو بعد صلاة تختارها.</li><li>تنبيه لكل صلاة: قبلها بدقايق، أو في ميعادها.</li><li>ذكر أو دعاء قصير خلال اليوم، وانت بتحدد كام مرة ومن الساعة كام لكام.</li><li>ذكر ثابت في شريط الإشعارات، أو ذكر قصير يطلع على الشاشة.</li><li>إشعار لما ينزل جديد في المكتبة.</li></ul><h2>الويدجت</h2><p>بيعرض ورد الوقت الحالي على الشاشة الرئيسية لموبايلك، وبدوسة واحدة يفتحهولك.</p><h2>التذكير مش بيوصل؟</h2><p>بعض الموبايلات بتقفل التطبيقات علشان توفّر البطارية. جوه التطبيق شاشة بتفحص الإشعارات، وبتبعت إشعار تجربة، وبتشرحلك الإعدادات حسب نوع موبايلك: سامسونج، شاومي، أوبو، هواوي.</p>`,
    cta: ["خلّي التذكير عليه", "اختار اللي يناسبك، وغيّره في أي وقت."],
    faq: [["فيه صوت أذان؟", "أيوه، من الإصدار 2: تختار لكل صلاة أذان كامل أو نغمة قصيرة أو من غير تنبيه. الأذان مش هيشتغل والموبايل صامت، وعلى الآيفون الإشعار بيشغّل أوله بس."], ["ليه التنبيه بيتأخر؟", "أندرويد ممكن يأخّره علشان البطارية. اسمح لـ«أذكاري» بـ«المنبهات والتذكيرات» من إعدادات الموبايل علشان يوصل في ميعاده."], ["التذكيرات بتقف لوحدها؟", "بتتجدد كل ما تفتح التطبيق."]], rel: ["times", "adhkar", "privacy"] },
  { path: "/seniors/", crumb: "كبار السن", title: "تطبيق أذكار لكبار السن بخط كبير وأزرار واضحة", shot: "session", alt: "شاشة قراءة الذكر بخط كبير وتحتها العداد",
    description: "تطبيق أذكار ومواقيت صلاة سهل لوالدك ووالدتك: خط كبير، أزرار كبيرة، اختيارات أقل، من غير إعلانات تتداس بالغلط، ويشتغل من غير نت.",
    h1: "أذكار بخط كبير لوالدك ووالدتك", lead: "وضع كبار السن بيكبّر الخط والأزرار ويقلل الاختيارات، ومن غير إعلانات تتداس بالغلط.",
    prose: `<h2>إيه اللي بيتغير؟</h2><ul><li>خط أكبر، وأزرار أكبر، واختيارات أقل في الشاشة.</li><li>جدول المواقيت بيتحول لكارت واضح لكل يوم.</li><li>مساحة العد كبيرة، وفيه تراجع لو داس بالغلط.</li><li>على أندرويد ممكن يعدّ بأزرار الصوت بدل اللمس.</li><li>بيدعم قارئ الشاشة TalkBack على أندرويد.</li></ul><h2>تجهّزه لهم في خمس دقايق</h2><ol><li>نزّل التطبيق على موبايلهم. <a href="/install/">الطريقة هنا</a>.</li><li>شغّل «وضع كبار السن» من الإعدادات.</li><li>اختار مدينتهم علشان المواقيت.</li><li><a href="/wird/">ابعتلهم ورد جاهز</a> من موبايلك.</li><li>حط الويدجت على الشاشة الرئيسية.</li></ol>`,
    cta: ["جهّزه لحد بتحبه", "مرة واحدة، وبعدها يفتحه ويبدأ."],
    faq: [["محتاج نت على موبايلهم؟", "للتنزيل بس. بعدها الأذكار والمواقيت والقبلة شغالين من غير نت."], ["ممكن يدوسوا على إعلان أو يدفعوا بالغلط؟", "لأ، مفيش إعلانات ولا أي دفع جوه التطبيق."], ["الخط بيكبر لحد فين؟", "حجم خط الأذكار بتختاره من الإعدادات وانت شايف معاينة ليه، والتطبيق بيمشي مع تكبير الخط في الموبايل كمان."]], rel: ["wird", "install", "times"] },
];

const FAQ = [
  ["تطبيق أذكاري مجاني؟", "أيوه، مجاني ومن غير إعلانات ولا أي دفع جوه التطبيق."],
  ["التطبيق شغال من غير نت؟", "الأذكار ونص القرآن والتفسير ومواقيت الصلاة والقبلة شغالين من غير نت. التلاوات محتاجة نت، إلا السور اللي نزّلتها على موبايلك. والمكتبة محتاجة نت."],
  ["فيه نسخة آيفون؟", "أيوه، التطبيق موجود للآيفون على App Store، ولأندرويد على Google Play."],
  ["أحمّله منين؟", 'من <a href="https://play.google.com/store/apps/details?id=app.adhkari.android">Google Play</a> أو من <a href="https://apps.apple.com/app/id6854863574">App Store</a>.'],
  ["النصوص متراجعة؟", "النصوص منقولة من مصادر معروفة ومكتوب مصدر كل ذكر، لكن لسه مفيش مراجع مؤهل راجع النسخة دي. ولو لقيت غلط بلّغنا."],
  ["بيعرف مكاني؟", "بس لو دوست «حدّد مكاني تلقائي». المكان بيفضل على موبايلك ومش بيتبعت لحد، وتقدر تختار مدينتك بنفسك بداله."],
  ["محتاج أعمل حساب؟", "لأ، مفيش حساب ولا تسجيل ولا رقم موبايل."],
  ["المواقيت محسوبة إزاي؟", "على الموبايل نفسه، بطريقة الجهة المعتمدة في بلدك لو متاحة. في مصر: الهيئة المصرية العامة للمساحة. وتقدر تغيّر الطريقة أو تزوّد وتنقص دقايق على حسب مسجدك."],
  ["لو غيّرت موبايلي، بياناتي بتروح؟", "أيوه. بياناتك محفوظة على موبايلك بس، ومفيش حساب ولا نسخة على النت، فالموبايل الجديد بيبدأ من الأول."],
  ["فيه صوت أو أذان؟", "أيوه، من الإصدار 2: تلاوات القرآن من موقع mp3quran.net، وأذان كامل وقت الصلاة لو اخترته. الأذكار نفسها مفيهاش تسجيلات صوت."],
  ["فيه قرآن؟", "أيوه، من الإصدار 2: المصحف كامل بنص مشروع تنزيل، بتنسيق التطبيق مش صورة من المصحف المطبوع، ومعاه التفسير الميسر والبحث والعلامات والختمة."],
  ["الجديد ده على الآيفون؟", "الإصدار 2 بينزل على أندرويد الأول، ونسخة الآيفون بتوصلها بعده. لحد ما توصلها، القرآن والتلاوات والأذان الكامل والختمة مش موجودين على الآيفون."],
  ["التطبيق بالإنجليزي؟", 'الواجهة بالعربي أو الإنجليزي، والأذكار نفسها بالعربي. <a href="/en/" hreflang="en" lang="en">English page</a>.'],
  ["مساحته قد إيه؟", "المساحة مكتوبة في صفحة التطبيق على المتجر، وبتختلف حسب الموبايل."],
];

const info = {
  "/features/": (ctx) => page(ctx, { path: "/features/", crumb: "المميزات", title: "مميزات تطبيق أذكاري للأندرويد والآيفون | أذكاري",
    description: "كل اللي في تطبيق أذكاري: أذكار بمصدرها، القرآن والتلاوات والختمة، الأذان ومواقيت الصلاة والقبلة، ورد خاص، حفظ، ووضع كبار السن. من غير إعلانات.",
    h1: "كل اللي في تطبيق أذكاري", lead: "تطبيق هادي، مجاني، من غير إعلانات. وأهم حاجاته شغالة من غير نت.",
    body: `${rel("adhkar", "wird", "memorize", "reminders", "seniors", "times", "qibla", "tasbih", "hijri").replace("كمّل من هنا", "اختار ميزة")}
<section class="prose"><h2>الجديد في الإصدار 2</h2><p>على أندرويد الأول، ونسخة الآيفون بتوصلها بعده.</p><ul><li><strong>القرآن:</strong> المصحف كامل بتلات طرق عرض، وفهرس للسور والأجزاء، وبحث، وعلامات، و«كمّل القراءة» من مكانك، والتفسير الميسر. شغّال من غير نت.</li><li><strong>الاستماع:</strong> تلاوات حفص عن عاصم لقرّاء كتير من <a href="https://www.mp3quran.net" rel="noopener">mp3quran.net</a>، مع تلوين الآية اللي بتتقري (في التلاوات اللي ليها توقيت)، وتكرارها للحفظ. محتاج نت، إلا السور اللي نزّلتها.</li><li><strong>الأذان:</strong> أذان كامل وقت الصلاة للصلوات اللي تختارها.</li><li><strong>الختمة:</strong> خطة على أيام أو دقايق، ولو فاتك يوم الباقي بيتوزع من غير لوم. وختمة للعيلة بلينكات، من غير حساب.</li><li><strong>رمضان والجمعة:</strong> كارت في وقته، وتذكير السحور والمغرب لو حبيت.</li><li><strong>ابعت ذكر:</strong> لينك يفتح الذكر في التطبيق، واللي وصله يرد عليك إنه قراه.</li></ul></section>
<div class="split"><section class="prose"><h2>وكمان</h2><ul><li>مشاركة أي ذكر كصورة جاهزة لواتساب، بأشكال وألوان مختلفة.</li><li>تقويم هادي للأيام اللي قريت فيها. مفيش سلسلة بتتكسر لو فات يوم.</li><li>مفضلة، وبحث ما بيفرقش معاه التشكيل ولا الهمزات.</li><li>شكل فاتح وداكن.</li><li>تبليغ عن مشكلة برسالة على واتساب.</li><li>مكتبة صور ومقالات، ودي محتاجة نت.</li><li>واجهة بالعربي والإنجليزي.</li></ul><h2>اللي مش موجود</h2><p>مفيش تسجيلات صوت للأذكار، ولا تسميع يصححلك القراءة، ولا صفحات مصوّرة من المصحف المطبوع. وعلى الآيفون مفيش ذكر فوق التطبيقات ولا عدّ بأزرار الصوت ولا إشعار شاشة القفل.</p></section>${shot("calendar", "تقويم الأيام اللي قريت فيها")}</div>${cta(ctx, "جرّبه بنفسك", "من Google Play أو App Store.")}` }),
  "/install/": (ctx) => { const items = [
    ["التحديث بيحصل إزاي؟", "من المتجر، زي أي تطبيق، وبياناتك بتفضل."],
    ["شغال على أنهي موبايلات؟", "أندرويد 7 أو أحدث، وآيفون بنظام iOS 15 أو أحدث."],
    ["كنت مثبّت الملف القديم من الموقع؟", "النسخة دي منفصلة عن نسخة المتجر. ثبّت من Google Play، وبعد ما تتأكد إن كل حاجة تمام امسح القديمة. بياناتها ما بتتنقلش."]];
    return page(ctx, { path: "/install/", crumb: "طريقة التثبيت", title: "تحميل تطبيق أذكاري من Google Play وApp Store | أذكاري",
      description: "حمّل تطبيق أذكاري مجانًا من Google Play للأندرويد أو من App Store للآيفون. من غير إعلانات، والأذونات اللي بيطلبها وليه.",
      h1: "تحميل تطبيق أذكاري وتثبيته", lead: "من المتجر على موبايلك.",
      body: `${download(ctx)}<ol class="steps"><li><h2>اختار متجرك</h2><p>أندرويد: Google Play. آيفون: App Store.</p></li><li><h2>ثبّته</h2><p>دوس «تثبيت» أو «تحميل» من صفحة المتجر.</p></li><li><h2>افتحه</h2><p>والتحديثات بتوصلك من المتجر.</p></li></ol>
<section class="prose"><h2>الأذونات على أندرويد وليه بيطلبها</h2><ul><li><strong>الإشعارات:</strong> للتذكيرات اللي تختارها.</li><li><strong>المكان:</strong> اختياري، للمواقيت والقبلة، وبيفضل على موبايلك.</li><li><strong>المنبهات والتذكيرات:</strong> علشان تنبيه الصلاة يوصل في ميعاده.</li><li><strong>الإنترنت:</strong> للمكتبة، وللتلاوات، ولأخبار التطبيق، ولعدّ مجهول للتثبيت وفتح التطبيق والمشاركات.</li><li><strong>تشغيل الصوت في الخلفية:</strong> للأذان وقت الصلاة، وللتلاوة والشاشة مقفولة.</li><li><strong>الظهور فوق التطبيقات:</strong> اختياري، لو شغّلت «ذكر على الشاشة».</li><li><strong>الاهتزاز، والتشغيل بعد إعادة تشغيل الموبايل:</strong> للعداد، ولإعادة جدولة التذكيرات.</li></ul></section>${faq(items)}${rel("adhkar", "seniors", "privacy")}`, data: [faqData(items)] }); },
  "/faq/": (ctx) => page(ctx, { path: "/faq/", crumb: "أسئلة شائعة", title: "أسئلة شائعة عن تطبيق أذكاري | أذكاري", description: "هل تطبيق أذكاري مجاني؟ شغال من غير نت؟ فيه نسخة آيفون؟ بيعرف مكاني؟ إجابات قصيرة ومباشرة عن التطبيق.",
    h1: "أسئلة شائعة عن تطبيق أذكاري", body: `${faq(FAQ, "الأسئلة").replaceAll("<details>", "<details open>")}${rel("install", "privacy", "adhkar")}`, data: [faqData(FAQ)] }),
  "/privacy/": (ctx) => page(ctx, { path: "/privacy/", crumb: "الخصوصية", title: "سياسة الخصوصية لتطبيق أذكاري | أذكاري", description: "تطبيق أذكاري من غير حساب ولا إعلانات ولا تتبّع، وبيعدّ بشكل مجهول التثبيتات وفتح التطبيق والمشاركات بس. إيه اللي بيتحفظ على جهازك، والأذونات وسببها.",
    h1: "سياسة الخصوصية لتطبيق أذكاري", body: `<section class="prose">${ctx.privacy}<h2>نسخة الآيفون</h2><p>بتطلب إذن الإشعارات للتذكيرات، وإذن المكان لو عاوز المواقيت والقبلة من مكانك. باقي أذونات أندرويد مش موجودة فيها. وبياناتها ممكن تدخل في نسخة iCloud الاحتياطية لموبايلك لو شغّلتها.</p><h2>الموقع ده</h2><p>من غير كوكيز ولا أدوات تتبّع. السبحة بتحفظ العدد، والموقع بيحفظ اختيارك للوضع الفاتح أو الداكن، في متصفحك بس. ومثل أي موقع على النت، يرى مزوّد الاستضافة عنوان IP الذي جاء منه الطلب ووقته.</p></section>${rel("faq", "install", "adhkar")}` }),
  "/about/": (ctx) => page(ctx, { path: "/about/", crumb: "عن التطبيق", title: "عن تطبيق أذكاري: مصادره وطريقته | أذكاري", description: "تطبيق أذكاري مكان هادي للأذكار من غير إعلانات. مصادر النصوص، وحالة المراجعة، وطريقة حساب المواقيت والقبلة والتاريخ الهجري.",
    h1: "عن تطبيق أذكاري", lead: "مكان هادي في موبايلك: تفتحه، تبدأ الذكر، ومفيش حاجة تشتتك.",
    body: `<section class="prose"><h2>مصادر النصوص</h2><ul><li>الآيات: <a href="https://tanzil.net" rel="noopener">مشروع تنزيل</a>، النص العثماني، من غير أي تعديل.</li><li>أذكار الصباح والمساء: قاعدة بيانات <a href="https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB" rel="noopener">Seen-Arabic</a>، رخصة MIT.</li><li>الأحاديث: <a href="https://hadeethenc.com/ar" rel="noopener">موسوعة الأحاديث النبوية</a>، منقولة بحكمها وتخريجها زي ما هي.</li><li>التفسير الميسر: <a href="https://quranenc.com" rel="noopener">QuranEnc.com</a>، من غير أي تعديل.</li><li>التلاوات: <a href="https://www.mp3quran.net" rel="noopener">mp3quran.net</a>، بتتشغّل من عندهم.</li><li>تسجيل الأذان: عاقب عزيز، من Wikimedia Commons برخصة CC0.</li></ul><h2>حالة المراجعة</h2><p>لسه مفيش مراجع مؤهل راجع النصوص، ومش هنقول غير كده لحد ما المراجعة تخلص. علشان كده الموقع كمان مفيهوش نصوص أذكار.</p><h2>المواقيت والقبلة والتاريخ</h2><ul><li>مواقيت الموقع ${METHOD}. اتقارنت بحساب فلكي مستقل لعواصم الـ27 محافظة على مدار سنة، والفرق كان دقيقة بالكتير.</li><li>اتجاه القبلة: أقصر طريق على سطح الأرض من وسط المدينة للكعبة، من الشمال الحقيقي.</li><li>التاريخ الهجري: تقويم أم القرى، وممكن يفرق يوم عن الرؤية في مصر.</li><li>أماكن المدن: Natural Earth.</li></ul><h2>الكود مفتوح للاطلاع</h2><p>تقدر تشوفه على <a href="https://github.com/ahmedsaeedzahran2515/Adhkari" rel="noopener">GitHub</a>.</p><h2>برنامجنا التاني</h2><p><a href="https://quran-tilawa-xi.vercel.app/" rel="noopener">برنامج تلاوة وحفظ القرآن</a>: تلاوة بخط كبير، واستماع، وحفظ وتسميع، ودروس تجويد.</p></section>${rel("adhkar", "privacy", "faq")}` }),
};

/* ---------- home ---------- */
const HOME_FAQ = [0, 1, 2, 4, 5].map((i) => FAQ[i]);
const HOME_FAQ_EN = [["Is Adhkari free?", "Yes. It is free, with no ads and no payments inside the app."], ["Does it work offline?", "Adhkar, the Quran text and its tafsir, prayer times and the qibla work without the internet. Recitations need it unless you downloaded the surah, and so does the library."], ["Is there an iPhone version?", "Yes. It is on the App Store, and the Android app is on Google Play. Version 2, with the Quran, recitations, the adhan and the khatma, comes to Android first and to the iPhone after it."], ["Have the texts been reviewed?", "Every dhikr shows its source, but a qualified reviewer has not checked this version yet."], ["Does it know my location?", "Only if you ask it to find you. The location stays on your phone, and you can choose your city by hand instead."]];
const home = (ctx) => page(ctx, { path: "/", script: "home", alternates: [["ar", "/"], ["en", "/en/"], ["x-default", "/"]], title: "تطبيق أذكاري: أذكار ومواقيت الصلاة بدون إعلانات",
  description: "تطبيق أذكار مجاني للأندرويد والآيفون: أذكار الصباح والمساء والنوم بمصدرها، مواقيت الصلاة والقبلة وسبحة. من غير إعلانات، وشغّال من غير نت.",
  body: ctx.home.ar.replace("<!--more-->", `<section class="intro-text"><h2>إيه هو تطبيق أذكاري؟</h2><p>أذكاري تطبيق مجاني للأندرويد والآيفون فيه أذكار الصباح والمساء والنوم وبعد الصلاة، ومواقيت الصلاة، واتجاه القبلة، وسبحة. مفيهوش إعلانات ولا حساب ولا تتبّع، والأذكار والمواقيت والقبلة فيه شغالين من غير نت. والإصدار 2، على أندرويد الأول، بيضيف القرآن والتلاوات والأذان والختمة.</p></section>${more([RELATED.times, RELATED.qibla, RELATED.hijri, RELATED.tasbih, RELATED.adhkar, RELATED.memorize], "استخدمها من هنا على طول").replace("<h2 ", "<h2 ")}${faq(HOME_FAQ)}`), data: [faqData(HOME_FAQ)] });
const english = (ctx) => page(ctx, { path: "/en/", lang: "en", script: "home", alternates: [["ar", "/"], ["en", "/en/"], ["x-default", "/"]], title: "Adhkari: Adhkar, Prayer Times and Qibla App with No Ads",
  description: "A free, calm Android and iPhone app: morning, evening and sleep adhkar with their sources, prayer times, qibla and tasbih. No ads, no account, and it works offline.",
  body: ctx.home.en.replace("<!--more-->", `<section class="intro-text"><h2>What is Adhkari?</h2><p>Adhkari is a free Android and iPhone app with morning, evening, sleep and after-prayer adhkar, prayer times, the qibla and a tasbih counter. It has no ads, no account and no tracking. Version 2, on Android first, adds the whole Quran with the Muyassar tafsir, recitations from mp3quran.net, the adhan, a khatma plan and cards for Ramadan and Friday. The app is in Arabic and English; the adhkar are in Arabic.</p></section>${faq(HOME_FAQ_EN, "Questions")}`), data: [faqData(HOME_FAQ_EN)] });
const missing = (ctx) => page(ctx, { path: "/404", noindex: true, title: "الصفحة مش موجودة | أذكاري", description: "الصفحة مش موجودة.", h1: "الصفحة دي مش موجودة", lead: "ممكن اللينك اتغير أو مكتوب غلط. دوّر من هنا:", body: rel("times", "qibla", "tasbih", "adhkar", "install", "faq") });

const DAILY = { "/prayer-times/": hub, "/hijri/": hijriPage, ...Object.fromEntries(places.map((p) => [`/prayer-times/${p.slug}/`, (ctx, day) => city(ctx, day, p)])) };
const STATIC = { "/": home, "/en/": english, "/qibla/": qiblaPage, "/tasbih/": tasbihPage, ...info, ...Object.fromEntries(FEATURES.map((f) => [f.path, (ctx) => feature(ctx, f)])) };
export const paths = [...Object.keys(STATIC), ...Object.keys(DAILY)];
export function render(ctx, path, now = new Date()) { const make = STATIC[path] ?? DAILY[path]; return make ? make(ctx, today(now)) : null; }
export const notFound = missing;

export const robots = (o) => `# Everyone is welcome, search engines and AI assistants alike.
User-agent: *
Allow: /

Sitemap: ${o}/sitemap.xml
`;
export const sitemap = (o, built, now = new Date()) => `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">
${paths.map((p) => `<url><loc>${o}${p}</loc><lastmod>${DAILY[p] ? iso(today(now)) : built}</lastmod>${p === "/" || p === "/en/" ? `<xhtml:link rel="alternate" hreflang="ar" href="${o}/"/><xhtml:link rel="alternate" hreflang="en" href="${o}/en/"/><xhtml:link rel="alternate" hreflang="x-default" href="${o}/"/>` : ""}</url>`).join("\n")}
</urlset>
`;
export const llms = (o, version) => `# أذكاري (Adhkari)

> Free Android and iPhone app for adhkar, prayer times, qibla and tasbih. No ads, no account, no tracking. Adhkar, prayer times and the qibla work offline. تطبيق مجاني للأذكار ومواقيت الصلاة والقبلة والسبحة، من غير إعلانات.

Facts:
- Platform: Android 7.0 and newer (https://play.google.com/store/apps/details?id=app.adhkari.android), and iPhone with iOS 15 or newer (https://apps.apple.com/app/id6854863574).
- Version: ${version}. A qualified reviewer has not checked its religious texts yet.
- Price: free, with no ads and no payments in the app.
- Languages: Arabic and English interface; the adhkar are in Arabic.
- Sources of the texts: Tanzil Project (Quran), QuranEnc.com (Muyassar tafsir), HadeethEnc.com (hadiths), Seen-Arabic (morning and evening adhkar).
- Prayer times in Egypt: Egyptian General Authority of Survey method (Fajr 19.5°, Isha 17.5°).
- Version 2 (Android first, iPhone after it): the whole Quran, Hafs recitations streamed or downloaded from mp3quran.net (they need the internet unless downloaded), a full adhan at prayer time, a khatma plan and a family khatma by links, and Ramadan and Friday cards. No audio for the adhkar. The Quran pages are laid out by the app, not images of a printed mushaf.

## Tools, updated daily
- [مواقيت الصلاة في مصر](${o}/prayer-times/): prayer times today in the 27 governorates of Egypt
${places.map((p) => `- [مواقيت الصلاة في ${label(p)}](${o}/prayer-times/${p.slug}/): ${p.en}, today and 30 days`).join("\n")}
- [التاريخ الهجري اليوم](${o}/hijri/): the Hijri date today and a converter
- [اتجاه القبلة](${o}/qibla/): the bearing for every governorate
- [سبحة إلكترونية](${o}/tasbih/): a counter in the browser

## The app
${[...FEATURES.map((f) => [f.path, f.crumb, f.description]), ["/install/", "طريقة التثبيت", "Download and install"], ["/faq/", "أسئلة شائعة", "Questions and answers"], ["/privacy/", "الخصوصية", "Privacy policy"], ["/about/", "عن التطبيق", "Sources, review status and methods"], ["/en/", "English", "The page of the app in English"]].map(([u, t, d]) => `- [${t}](${o}${u}): ${d}`).join("\n")}
`;
