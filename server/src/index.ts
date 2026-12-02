import { classify, RULE_CATEGORY, type Classification, type SpamCategory } from "./classify";
import { openDigestIssue, openProposalPR, type Proposal } from "./github";
import { normalize, scrub, toTerm } from "./text";

export interface Env {
  DB: D1Database;
  ANTHROPIC_API_KEY: string;
  GITHUB_TOKEN?: string;
  GITHUB_REPO?: string;
  MIN_REPORTERS?: string;
  DAILY_AI_LIMIT?: string;
}

const MAX_PER_INSTALL_PER_DAY = 20;
const MAX_PER_IP_PER_DAY = 60;
const DAY = 24 * 3600 * 1000;

interface ReportBody {
  text?: unknown;
  kind?: unknown;
  installId?: unknown;
  platform?: unknown;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (url.pathname === "/health") return json({ ok: true });
    if (url.pathname === "/v1/report" && request.method === "POST") return handleReport(request, env);
    return json({ error: "not_found" }, 404);
  },

  async scheduled(_event: ScheduledController, env: Env): Promise<void> {
    await runDigest(env);
  },
};

async function handleReport(request: Request, env: Env): Promise<Response> {
  // Büyük gövdeleri hiç okumadan reddet
  if (Number(request.headers.get("content-length") ?? "0") > 8192) return json({ error: "too_large" }, 413);
  let body: ReportBody;
  try {
    const raw = await request.text();
    if (raw.length > 8192) return json({ error: "too_large" }, 413);
    body = JSON.parse(raw) as ReportBody;
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  const kind = body.kind === "missed_spam" || body.kind === "wrongly_blocked" ? body.kind : null;
  const installId = typeof body.installId === "string" && /^[0-9a-fA-F-]{16,64}$/.test(body.installId) ? body.installId : null;
  const rawText = typeof body.text === "string" ? body.text.trim() : "";
  if (!kind || !installId || rawText.length < 10 || rawText.length > 2000) return json({ error: "invalid_report" }, 400);
  const platform = body.platform === "ios" ? body.platform : null;

  const now = Date.now();
  const installHash = await sha256(`install:${installId}`);
  // IP'yi saklamıyoruz; günlük değişen tuzla özetini sadece hız sınırı için tutuyoruz.
  const ip = request.headers.get("cf-connecting-ip") ?? "?";
  const ipHash = await sha256(`ip:${new Date(now).toISOString().slice(0, 10)}:${ip}`);

  const since = now - DAY;
  const counts = await env.DB.prepare(
    `SELECT
       (SELECT COUNT(*) FROM reports WHERE install_hash = ?1 AND created_at > ?3) AS by_install,
       (SELECT COUNT(*) FROM reports WHERE ip_hash = ?2 AND created_at > ?3) AS by_ip,
       (SELECT COUNT(*) FROM reports WHERE ai_json IS NOT NULL AND created_at > ?3) AS ai_today`,
  ).bind(installHash, ipHash, since).first<{ by_install: number; by_ip: number; ai_today: number }>();
  if ((counts?.by_install ?? 0) >= MAX_PER_INSTALL_PER_DAY || (counts?.by_ip ?? 0) >= MAX_PER_IP_PER_DAY) {
    return json({ error: "rate_limited" }, 429);
  }

  const text = scrub(rawText);
  // Günlük yapay zekâ bütçesi: biri çok sayıda IP'den saldırsa bile fatura sınırlı kalır.
  // Sınır aşılırsa bildirim yine kaydedilir, özet issue'da insan inceler.
  const aiLimit = Number(env.DAILY_AI_LIMIT ?? "1000") || 1000;
  let ai: Classification | null = null;
  if ((counts?.ai_today ?? 0) < aiLimit) {
    try {
      ai = await classify(env.ANTHROPIC_API_KEY, text, kind);
    } catch (e) {
      console.error("classify failed", e instanceof Error ? e.message : "unknown");
    }
  }

  const inserted = await env.DB.prepare(
    `INSERT INTO reports (created_at, kind, text, install_hash, ip_hash, platform, is_spam, confidence, ai_json)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) RETURNING id`,
  ).bind(
    now, kind, text, installHash, ipHash, platform,
    ai ? (ai.is_unwanted_spam ? 1 : 0) : null, ai?.confidence ?? null, ai ? JSON.stringify(ai) : null,
  ).first<{ id: number }>();

  // Sadece "kaçan spam" bildirimlerinden ve yapay zekânın emin olduğu durumlarda aday kelime toplanır.
  const ruleCategory = ai && ai.category in RULE_CATEGORY ? RULE_CATEGORY[ai.category as SpamCategory] : null;
  if (kind === "missed_spam" && ai?.is_unwanted_spam && ruleCategory && ai.confidence !== "low" && inserted) {
    const stmts: D1PreparedStatement[] = [];
    let found = 0;
    for (const c of ai.candidates.slice(0, 8)) {
      const term = toTerm(c.text, c.type, ruleCategory);
      if (!term) continue;
      const norm = normalize(term.text);
      stmts.push(
        env.DB.prepare(
          `INSERT INTO candidates (norm, text, type, category, first_seen, example_report_id) VALUES (?, ?, ?, ?, ?, ?)
           ON CONFLICT(norm) DO NOTHING`,
        ).bind(norm, c.text, c.type, ruleCategory, now, inserted.id),
        env.DB.prepare(`INSERT OR IGNORE INTO candidate_reporters (norm, install_hash, ip_hash) VALUES (?, ?, ?)`).bind(norm, installHash, ipHash),
      );
      found++;
    }
    stmts.push(env.DB.prepare(`UPDATE reports SET candidates_found = ? WHERE id = ?`).bind(found, inserted.id));
    await env.DB.batch(stmts);
  }

  return json({
    ok: true,
    reviewed: ai !== null,
    isSpam: ai?.is_unwanted_spam ?? null,
    note: ai?.note ?? null,
  });
}

/** Zamanlanmış görev: yeterince bildirilen kelimeler için PR, incelenmesi gerekenler için özet issue. */
export async function runDigest(env: Env): Promise<void> {
  if (!env.GITHUB_TOKEN || !env.GITHUB_REPO) return;
  const minReporters = Number(env.MIN_REPORTERS ?? "3") || 3;

  const ready = await env.DB.prepare(
    `SELECT c.norm, c.text, c.type, c.category, COUNT(DISTINCT r.install_hash) AS reporters,
            COUNT(DISTINCT r.ip_hash) AS networks, rep.text AS example
     FROM candidates c
     JOIN candidate_reporters r ON r.norm = c.norm
     LEFT JOIN reports rep ON rep.id = c.example_report_id
     WHERE c.status = 'pending'
     GROUP BY c.norm
     HAVING reporters >= ?1 AND networks >= ?1
     LIMIT 30`,
  ).bind(minReporters).all<{
    norm: string; text: string; type: "brand" | "phrase" | "domain"; category: string; reporters: number; example: string;
  }>();

  const proposals: Proposal[] = [];
  for (const row of ready.results) {
    const term = toTerm(row.text, row.type, row.category);
    if (term) proposals.push({ term, original: row.text, reporters: row.reporters, example: row.example ?? "" });
  }
  if (proposals.length) {
    const url = await openProposalPR(env.GITHUB_TOKEN, env.GITHUB_REPO, proposals);
    console.log("öneri PR", url);
    await env.DB.batch(
      ready.results.map((r) => env.DB.prepare(`UPDATE candidates SET status = 'proposed' WHERE norm = ?`).bind(r.norm)),
    );
  }

  // Yanlış engelleme bildirimleri (yapay zekâ da normal bulduysa) ve kelime çıkmayan kaçan spamler.
  const needsReview = `(
    (kind = 'wrongly_blocked' AND (is_spam = 0 OR is_spam IS NULL)) OR
    (kind = 'missed_spam' AND is_spam = 1 AND confidence != 'low' AND candidates_found = 0) OR
    (kind = 'missed_spam' AND is_spam IS NULL)
  )`;
  const pending = await env.DB.prepare(
    `SELECT id, kind, text, ai_json FROM reports WHERE digested = 0 AND ${needsReview} ORDER BY created_at LIMIT 50`,
  ).all<{ id: number; kind: string; text: string; ai_json: string | null }>();
  if (pending.results.length) {
    const items = pending.results.map((r) => ({
      kind: r.kind,
      text: r.text,
      note: r.ai_json ? ((JSON.parse(r.ai_json) as Classification).note ?? "") : "incelenemedi",
    }));
    const url = await openDigestIssue(env.GITHUB_TOKEN, env.GITHUB_REPO, items);
    console.log("özet issue", url);
    await env.DB.batch(
      pending.results.map((r) => env.DB.prepare(`UPDATE reports SET digested = 1 WHERE id = ?`).bind(r.id)),
    );
  }
  // İnceleme gerektirmeyenler (ör. yapay zekânın spam bulduğu "yanlış engelleme" iddiaları) tekrar taranmasın.
  await env.DB.prepare(`UPDATE reports SET digested = 1 WHERE digested = 0 AND NOT ${needsReview}`).run();
}

async function sha256(s: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), { status, headers: { "Content-Type": "application/json; charset=utf-8" } });
}
