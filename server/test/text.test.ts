import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { insertTerms, normalize, scrub, toTerm } from "../src/text";

const rules = readFileSync(new URL("../../Sources/FilterCore/Resources/rules.json", import.meta.url), "utf8");

describe("toTerm", () => {
  it("marka adını 'contains' kuralına çevirir", () => {
    expect(toTerm("CasiPop", "brand")).toEqual({ text: "casipop", weight: 12, match: "contains", category: "bahis" });
  });
  it("alan adını marka adına indirger, rakamları atar", () => {
    expect(toTerm("https://12starzbet.com/form", "domain")?.text).toBe("starzbet");
    expect(toTerm("tarafhizligiris.com", "domain")?.text).toBe("tarafhizligiris");
  });
  it("kısa link servislerini önermez", () => {
    expect(toTerm("t.ly", "domain")).toBeNull();
    expect(toTerm("mtd.s.gy", "domain")).toBeNull();
  });
  it("genel kelimeleri ve tek kelimelik ifadeleri reddeder", () => {
    expect(toTerm("Bonus", "brand")).toBeNull();
    expect(toTerm("kampanya", "phrase")).toBeNull();
    expect(toTerm("çekim", "phrase")).toBeNull();
    expect(toTerm("Aynı Site Farklı İsim", "phrase")).toEqual({ text: "ayni site farkli isim", weight: 6, match: "prefix", category: "bahis" });
  });
});

describe("insertTerms", () => {
  it("yeni terimleri ekler, sürümü artırır, geçerli JSON üretir", () => {
    const { json, added } = insertTerms(rules, [
      { text: "yenibahis", weight: 12, match: "contains", category: "bahis" },
      { text: "ozel yatirim kodu", weight: 6, match: "prefix", category: "bahis" },
    ]);
    const before = JSON.parse(rules), after = JSON.parse(json);
    expect(added).toHaveLength(2);
    expect(after.version).toBe(before.version + 1);
    expect(after.terms.length).toBe(before.terms.length + 2);
    expect(after.terms.at(-1)).toEqual({ text: "ozel yatirim kodu", weight: 6, category: "bahis" });
    expect(after.safe).toEqual(before.safe);
  });
  it("listede olanları tekrar eklemez", () => {
    const { json, added } = insertTerms(rules, [{ text: "casipop", weight: 12, match: "contains", category: "bahis" }]);
    expect(added).toHaveLength(0);
    expect(json).toBe(rules);
  });
});

describe("gerçek kurumlar korunur", () => {
  it("dolandırıcılıkta 'marka' diye gelen kurum adı reddedilir", () => {
    expect(toTerm("PTT", "brand", "dolandiricilik")).toBeNull();
    expect(toTerm("Ziraat Bankası", "brand", "dolandiricilik")).toBeNull();
  });
  it("kurum adı, alanı ya da benzeri listeye eklenmez", () => {
    const bad = [
      toTerm("yurticikargo.com", "domain", "dolandiricilik"),
      toTerm("ptt-teslimat-tr.com", "domain", "dolandiricilik"),
      toTerm("yurtiçi kargo", "phrase", "dolandiricilik"),
      toTerm("turkiye.gov.tr", "domain", "dolandiricilik"),
    ].filter((t) => t !== null);
    const { added } = insertTerms(rules, bad);
    expect(added).toHaveLength(0);
  });
  it("kurumla ilgisi olmayan dolandırıcılık ifadesi eklenir", () => {
    const t = toTerm("teslimat ücreti ödenmemiştir", "phrase", "dolandiricilik")!;
    expect(insertTerms(rules, [t]).added).toEqual([{ text: "teslimat ucreti odenmemistir", weight: 6, match: "prefix", category: "dolandiricilik" }]);
  });
});

describe("scrub (uygulamalarla aynı sonuç)", () => {
  it("kişisel bilgileri siler, linki ve tutarı korur", () => {
    const s = scrub("Sayın Ayşe Yılmaz, ali.veli@gmail.com HESABINA 1000 TL! Ara: 0532 123 45 67 / +90 850 555 12 34 TC 12345678901 https://t.ly/casipopsms");
    for (const x of ["Ayşe", "ali.veli", "532", "850 555", "12345678901"]) expect(s).not.toContain(x);
    expect(s).toContain("1000 TL");
    expect(s).toContain("t.ly/casipopsms");
  });
  it("hitaptan sonraki küçük harfli kelimeler kalır", () => {
    expect(scrub("SAYIN Ali, hesabına bonus yüklendi")).toBe("SAYIN [isim], hesabına bonus yüklendi");
    expect(scrub("değerli üyemiz bonusunuz hazır")).toBe("değerli üyemiz bonusunuz hazır");
  });
});

it("normalize", () => {
  expect(normalize("  ÇEVRİMSİZ   Bonus! ")).toBe("cevrimsiz bonus");
});

import { oneLine } from "../src/github";
describe("oneLine (GitHub'a giden kullanıcı metni)", () => {
  it("link, resim, HTML ve @bahsetme çalışmaz", () => {
    const s = oneLine("![x](https://kotu.site/a.png) <img src=x> @kullanici [tıkla](http://a.b) | kırık");
    expect(s).not.toMatch(/(^|[^\\])!\[/);
    expect(s).not.toMatch(/(^|[^\\])</);
    expect(s).not.toContain("@k");
    expect(s).not.toContain("https://");
    expect(s).toContain("\\|");
  });
});
