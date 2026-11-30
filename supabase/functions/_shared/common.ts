import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

export const cors: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-device-hash",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", ...cors },
  });
}

export function admin(): SupabaseClient {
  return createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

export async function requireUser(req: Request): Promise<string | null> {
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return null;
  const { data, error } = await admin().auth.getUser(token);
  return error || !data.user ? null : data.user.id;
}

export function safeEqual(a: string | null, b: string | null): boolean {
  if (!a || !b) return false;
  const ea = new TextEncoder().encode(a), eb = new TextEncoder().encode(b);
  let diff = ea.length ^ eb.length;
  for (let i = 0; i < Math.max(ea.length, eb.length); i++) diff |= (ea[i] ?? 0) ^ (eb[i] ?? 0);
  return diff === 0;
}

// ---------- KKIAPAY ----------
export interface KkTx { transactionId: string; status: string; amount: number; partnerId?: string | null; [k: string]: unknown }

export interface KkConfig { publicKey: string; privateKey: string; secretKey: string; sandbox: boolean }

/** Keys come from Edge Function secrets if set, otherwise from the service-role-only app_secrets table. */
export async function kkConfig(): Promise<KkConfig> {
  const env = (k: string) => (Deno.env.get(k) ?? "").trim();
  let vals: Record<string, string> = {};
  if (!env("KKIAPAY_PUBLIC_KEY")) {
    const { data } = await admin().from("app_secrets").select("key, value").like("key", "KKIAPAY_%");
    vals = Object.fromEntries((data ?? []).map((r: { key: string; value: string }) => [r.key, r.value.trim()]));
  }
  const get = (k: string) => env(k) || vals[k] || "";
  return {
    publicKey: get("KKIAPAY_PUBLIC_KEY"),
    privateKey: get("KKIAPAY_PRIVATE_KEY"),
    secretKey: get("KKIAPAY_SECRET"),
    sandbox: get("KKIAPAY_SANDBOX").toLowerCase() === "true",
  };
}

export async function kkVerify(transactionId: string): Promise<KkTx | null> {
  const c = await kkConfig();
  const base = c.sandbox ? "https://api-sandbox.kkiapay.me" : "https://api.kkiapay.me";
  const res = await fetch(`${base}/api/v1/transactions/status`, {
    method: "POST",
    headers: { "Content-Type": "application/json", "x-api-key": c.publicKey, "x-private-key": c.privateKey, "x-secret-key": c.secretKey },
    body: JSON.stringify({ transactionId }),
  });
  if (!res.ok) {
    console.error(`kkiapay verify ${transactionId}: HTTP ${res.status} ${(await res.text().catch(() => "")).slice(0, 300)}`);
    return null;
  }
  return (await res.json()) as KkTx;
}

/** Only path that grants a paid subscription. Kkiapay's API is always asked directly. */
export async function settlePayment(paymentId: string, transactionId: string) {
  if (!/^[0-9a-f-]{36}$/i.test(paymentId) || !transactionId) return { ok: false, error: "BAD_INPUT" };
  const db = admin();
  const { data: p } = await db.from("payments").select("id, amount, status").eq("id", paymentId).maybeSingle();
  if (!p) return { ok: false, error: "PAYMENT_NOT_FOUND" };
  if (p.status === "success") return { ok: true, already: true };
  const tx = await kkVerify(transactionId);
  if (!tx) return { ok: false, error: "NOT_VERIFIED" };
  if (tx.status !== "SUCCESS") {
    if (["FAILED", "CANCELLED", "EXPIRED"].includes(String(tx.status))) {
      await db.from("payments").update({ status: "failed" }).eq("id", paymentId).eq("status", "pending");
    }
    return { ok: false, error: "NOT_PAID", status: tx.status };
  }
  if (tx.partnerId && tx.partnerId !== paymentId) return { ok: false, error: "MISMATCH" };
  const { data, error } = await db.rpc("confirm_payment", { p_payment: paymentId, p_tx: transactionId, p_amount: Number(tx.amount) });
  if (error) return { ok: false, error: error.message };
  return data;
}
