import { insertTerms, type Term } from "./text";

const API = "https://api.github.com";
const RULES_PATH = "Sources/FilterCore/Resources/rules.json";
const SAMPLES_PATH = "Sources/FilterCore/Resources/samples.json";

export interface Proposal {
  term: Term;
  original: string;
  reporters: number;
  example: string;
}

export interface DigestItem {
  kind: string;
  text: string;
  note: string;
}

class GitHub {
  constructor(private token: string, private repo: string) {}

  async call<T>(path: string, init: RequestInit = {}): Promise<T> {
    const res = await fetch(`${API}/repos/${this.repo}${path}`, {
      ...init,
      headers: {
        Authorization: `Bearer ${this.token}`,
        Accept: "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "damper-server",
        "Content-Type": "application/json",
      },
    });
    if (!res.ok) throw new Error(`GitHub ${init.method ?? "GET"} ${path}: ${res.status} ${await res.text()}`);
    return (await res.json()) as T;
  }

  async getFile(path: string, ref: string): Promise<{ content: string; sha: string }> {
    const f = await this.call<{ content: string; sha: string }>(`/contents/${path}?ref=${encodeURIComponent(ref)}`);
    return { content: fromBase64(f.content), sha: f.sha };
  }

  async putFile(path: string, branch: string, content: string, sha: string, message: string) {
    await this.call(`/contents/${path}`, {
      method: "PUT",
      body: JSON.stringify({ message, content: toBase64(content), sha, branch }),
    });
  }
}

/**
 * Yeterince bildirilen kelimeler için tek bir PR açar.
 * PR açılınca GitHub'daki testler çalışır: yeni kelimeler bir normal mesajı engellerse PR kırmızı olur.
 * Birleştirme (merge) her zaman insan onayıyla yapılır.
 */
export async function openProposalPR(token: string, repo: string, proposals: Proposal[]): Promise<string | null> {
  const gh = new GitHub(token, repo);
  const main = await gh.call<{ object: { sha: string } }>("/git/ref/heads/main");
  const stamp = new Date().toISOString().slice(0, 16).replace(/[-:T]/g, "");
  const branch = `oneri/${stamp}`;
  await gh.call("/git/refs", { method: "POST", body: JSON.stringify({ ref: `refs/heads/${branch}`, sha: main.object.sha }) });

  const rules = await gh.getFile(RULES_PATH, branch);
  const { json, added } = insertTerms(rules.content, proposals.map((p) => p.term));
  if (added.length === 0) return null;
  await gh.putFile(RULES_PATH, branch, json, rules.sha, `Kelime listesi: ${added.length} öneri`);

  // Örnek mesajlar testlere eklenir; böylece yeni kelimeler gerçekten işe yarıyor mu otomatik görülür.
  const samples = await gh.getFile(SAMPLES_PATH, branch);
  const parsed = JSON.parse(samples.content) as { spam: Record<string, string[]> };
  const pool = (parsed.spam["topluluk"] ??= []);
  const addedKeys = new Set(added.map((t) => t.text));
  for (const p of proposals) {
    if (addedKeys.has(p.term.text) && !pool.includes(p.example)) pool.push(p.example);
  }
  await gh.putFile(SAMPLES_PATH, branch, JSON.stringify(parsed, null, 2), samples.sha, "Test mesajları: bildirilen örnekler");

  const rows = proposals
    .filter((p) => addedKeys.has(p.term.text))
    .map((p) => `| ${oneLine(p.term.text)} | ${p.term.category} | ${p.term.match} | +${p.term.weight} | ${p.reporters} | ${oneLine(p.example)} |`);
  const body = [
    "Kullanıcı bildirimlerinden yapay zekânın çıkardığı yeni kelimeler. Her biri en az birkaç farklı kişi tarafından bildirildi.",
    "",
    "| Kelime | Tür | Eşleşme | Puan | Bildiren | Örnek mesaj |",
    "|---|---|---|---|---|---|",
    ...rows,
    "",
    "**Kontrol:** Testler yeşilse hiçbir normal mesaj (kargo, banka, alışveriş) engellenmiyor demektir. Uygun görmediğin satırı silip öyle birleştirebilirsin.",
  ].join("\n");
  const pr = await gh.call<{ html_url: string }>("/pulls", {
    method: "POST",
    body: JSON.stringify({ title: `Yeni spam kelimeleri (${added.length})`, head: branch, base: "main", body }),
  });
  return pr.html_url;
}

/** Yanlış engelleme bildirimleri ve kelime çıkarılamayan kaçan spamler için özet issue. */
export async function openDigestIssue(token: string, repo: string, items: DigestItem[]): Promise<string> {
  const gh = new GitHub(token, repo);
  const section = (kind: string, title: string) => {
    const list = items.filter((i) => i.kind === kind);
    if (list.length === 0) return [];
    return [`### ${title} (${list.length})`, "", ...list.map((i) => `- ${oneLine(i.text)}\n  - _Yapay zekâ:_ ${oneLine(i.note)}`), ""];
  };
  const body = [
    ...section("wrongly_blocked", "Yanlış engellendiği bildirilen mesajlar"),
    ...section("missed_spam", "Kaçan ama yeni kelime çıkarılamayan spamler"),
    "Bu mesajlar kişisel bilgilerden temizlenmiştir. Gerekirse samples.json'a eklenip kurallar ayarlanmalı.",
  ].join("\n");
  const issue = await gh.call<{ html_url: string }>("/issues", {
    method: "POST",
    body: JSON.stringify({ title: `Bildirim özeti: ${items.length} mesaj incelemede`, body, labels: ["bildirim-ozeti"] }),
  });
  return issue.html_url;
}

/**
 * Kullanıcıdan gelen metni GitHub'da zararsız hale getirir: link, resim, HTML, @bahsetme
 * ve tablo bozma işe yaramaz; metin düz yazı olarak görünür.
 */
export function oneLine(s: string): string {
  const t = s
    .replace(/\s+/g, " ")
    .replace(/[\\`*_{}\[\]()<>#!|~]/g, (c) => "\\" + c)
    .replace(/@/g, "@\u200b")
    .replace(/:\/\//g, ":\u200b//")
    .trim();
  return t.length > 160 ? t.slice(0, 157) + "…" : t;
}

function toBase64(s: string): string {
  const bytes = new TextEncoder().encode(s);
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin);
}

function fromBase64(b64: string): string {
  const bin = atob(b64.replace(/\n/g, ""));
  return new TextDecoder().decode(Uint8Array.from(bin, (c) => c.charCodeAt(0)));
}
