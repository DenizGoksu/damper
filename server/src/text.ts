/** Metin yardımcıları: kişisel bilgi temizleme ve aday kelime normalleştirme. */

// Uygulamalardaki ReportScrubber ile aynı kurallar. Telefon zaten temizleyip gönderir;
// burada ikinci kez uygulanır (eski sürümler ya da elle gönderilen istekler için).
const SCRUB_RULES: [RegExp, string][] = [
  [/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g, "[e-posta]"],
  [/\bTR\s?\d{2}(?:\s?\d){22}\b/gi, "[iban]"],
  [/(?:\+?90[\s-]?)?\(?0?[2-58]\d{2}\)?[\s-]?\d{3}[\s-]?\d{2}[\s-]?\d{2}\b/g, "[telefon]"],
  [/\b\d{9,}\b/g, "[numara]"],
  [/\b((?:[Ss][Aa][Yy][IıiİYy][Nn])|(?:[Ss]evgili|SEVGİLİ|SEVGILI)|(?:[Dd]e[ğg]erli|DEĞERLİ|DEGERLI))\s+\p{Lu}[\p{L}.]*(?:\s+\p{Lu}[\p{L}.]*)?/gu, "$1 [isim]"],
];

export function scrub(text: string): string {
  return SCRUB_RULES.reduce((s, [re, tpl]) => s.replace(re, tpl), text);
}

/** Aday kelimeleri karşılaştırmak için: küçük harf, Türkçe karakterler katlanmış, tek boşluk. */
export function normalize(text: string): string {
  return text
    .toLocaleLowerCase("tr-TR")
    .replace(/ı/g, "i")
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .replace(/[^a-z0-9. ]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

/** Normal mesajlarda da geçen, tek başına asla kurala dönüşmemesi gereken kelimeler. */
const GENERIC = new Set([
  "bonus", "kampanya", "hediye", "kazan", "kazandin", "kazandiniz", "indirim", "kod", "kodu", "firsat",
  "ozel", "sana ozel", "size ozel", "hemen", "tikla", "nakit", "para", "tl", "uye", "uyelik", "kupon",
  "puan", "hesabiniz", "hesabinizda", "giris", "giris yap", "link", "aktif", "yatirim", "cekim", "kazanc",
]);

export const SHORTENERS = new Set([
  "t.ly", "tly.ac", "bit.ly", "bitly.com", "tinyurl.com", "cutt.ly", "rebrand.ly", "is.gd", "v.gd",
  "shorturl.at", "rb.gy", "ow.ly", "s.id", "tiny.cc", "s.gy", "short.gy", "bit.do", "gg.gg", "tr.link", "t.me",
]);

export type CandidateType = "brand" | "phrase" | "domain";

export interface Term {
  text: string;
  weight: number;
  match: "prefix" | "contains" | "exact";
  category: string;
}

/**
 * Yapay zekânın önerdiği adayı kurala çevirir; uygun değilse null.
 * Alan adları "12starzbet.com" → "starzbet" gibi marka adına indirgenir.
 */
export function toTerm(text: string, type: CandidateType, category = "bahis"): Term | null {
  let norm = normalize(text);
  if (type === "domain") {
    const host = norm.replace(/^https?\s*/, "").replace(/^www\./, "").split(/[ /]/)[0];
    if (SHORTENERS.has(host) || [...SHORTENERS].some((s) => host.endsWith("." + s))) return null;
    const labels = host.split(".").filter(Boolean);
    if (labels.length < 2) return null;
    norm = labels[labels.length - 2].replace(/\d+/g, "");
    type = "brand";
  }
  norm = norm.replace(/\./g, " ").replace(/\s+/g, " ").trim();
  if (norm.length < 4 || GENERIC.has(norm)) return null;
  if (type === "brand") {
    if (norm.includes(" ")) norm = norm.replace(/ /g, "");
    // Marka adına dayalı güçlü kural sadece bahis siteleri için; diğer türlerde marka diye
    // gelen şey çoğu zaman taklit edilen gerçek kurumdur.
    if (category !== "bahis" && type === "brand" && !text.includes(".")) return null;
    return { text: norm, weight: 12, match: "contains", category };
  }
  const words = norm.split(" ");
  if (words.length < 2 || words.length > 5) return null; // tek kelimelik ifadeler çok riskli
  return { text: norm, weight: 6, match: "prefix", category };
}

/**
 * rules.json'a yeni terimleri ekler; dosyanın elle düzenlenmiş biçimini korumak için metin olarak ekler.
 * Zaten listede olan (normalleştirilmiş hali aynı) terimler atlanır. Sürüm numarası bir artar.
 */
interface RulesShape {
  version: number;
  terms: { text: string }[];
  impersonation?: { trustedDomains: string[]; brands: { aliases: string[]; domains: string[]; hostHints?: string[] }[] };
}

/**
 * Gerçek kurumların adları ve adresleri (PTT, bankalar, kargo, e-Devlet…). Bunlara benzeyen bir terim
 * asla listeye eklenmez; yoksa sahte bir PTT mesajı yüzünden herkesin gerçek PTT mesajları engellenirdi.
 */
export function protectedNames(rules: RulesShape): string[] {
  const imp = rules.impersonation;
  if (!imp) return [];
  const names = new Set<string>();
  const domainLabels = (d: string) => d.split(".").filter((l) => l.length >= 3 && !["com", "gov", "net", "org", "edu"].includes(l));
  for (const b of imp.brands) {
    for (const a of b.aliases) names.add(normalize(a).replace(/ /g, ""));
    for (const h of b.hostHints ?? []) names.add(h);
    for (const d of b.domains) domainLabels(d).forEach((l) => names.add(l));
  }
  imp.trustedDomains.forEach((d) => domainLabels(d).forEach((l) => names.add(l)));
  return [...names].filter((n) => n.length >= 3);
}

export function isProtected(term: Term, names: string[]): boolean {
  const compact = term.text.replace(/ /g, "");
  return names.some((n) => compact === n || (term.match === "contains" && (n.includes(compact) || compact.includes(n))));
}

/**
 * rules.json'a yeni terimleri ekler; dosyanın elle düzenlenmiş biçimini korumak için metin olarak ekler.
 * Zaten listede olanlar ve gerçek kurum adlarına benzeyenler atlanır. Sürüm numarası bir artar.
 */
export function insertTerms(rulesJson: string, terms: Term[]): { json: string; added: Term[] } {
  const parsed = JSON.parse(rulesJson) as RulesShape;
  const existing = new Set(parsed.terms.map((t) => normalize(t.text).replace(/ /g, "")));
  const protectedList = protectedNames(parsed);
  const added: Term[] = [];
  for (const t of terms) {
    const key = t.text.replace(/ /g, "");
    if (existing.has(key) || isProtected(t, protectedList)) continue;
    existing.add(key);
    added.push(t);
  }
  if (added.length === 0) return { json: rulesJson, added };

  const marker = /\n  \],\n\n  "safe"/;
  const m = marker.exec(rulesJson);
  if (!m) throw new Error("rules.json biçimi beklenenden farklı (terms dizisinin sonu bulunamadı)");
  const lines = added.map((t) => {
    const match = t.match === "prefix" ? "" : `, "match": "${t.match}"`;
    return `    { "text": ${JSON.stringify(t.text)}, "weight": ${t.weight}${match}, "category": ${JSON.stringify(t.category)} }`;
  });
  let json = rulesJson.slice(0, m.index) + ",\n" + lines.join(",\n") + rulesJson.slice(m.index);
  json = json.replace(/"version": (\d+)/, (_, v) => `"version": ${Number(v) + 1}`);
  JSON.parse(json); // bozuk JSON asla gönderilmez
  return { json, added };
}
