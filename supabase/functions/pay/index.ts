// POST /functions/v1/pay
//   { action: "create", plan: "weekly"|"monthly" } -> { payment_id, amount, public_key, sandbox }
//   { action: "verify", payment_id, transaction_id } -> grants the subscription once Kkiapay confirms
//   { action: "status", payment_id } -> { status }
import { admin, cors, json, kkConfig, requireUser, settlePayment } from "../_shared/common.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "POST") return json({ error: "METHOD" }, 405);
  const uid = await requireUser(req);
  if (!uid) return json({ ok: false, error: "UNAUTHORIZED" }, 401);
  const body = await req.json().catch(() => ({}));
  const db = admin();

  if (body.action === "create") {
    const plan = body.plan === "monthly" ? "monthly" : body.plan === "weekly" ? "weekly" : null;
    if (!plan) return json({ ok: false, error: "BAD_PLAN" }, 400);
    const { data: s } = await db.from("app_settings").select("value").eq("key", plan === "weekly" ? "price_weekly" : "price_monthly").single();
    const amount = Number(s?.value);
    const c = await kkConfig();
    if (!c.publicKey) return json({ ok: false, error: "PAYMENT_NOT_CONFIGURED" }, 503);
    const { data: p, error } = await db.from("payments").insert({ user_id: uid, plan, amount }).select("id").single();
    if (error) return json({ ok: false, error: error.message }, 500);
    return json({ ok: true, payment_id: p.id, amount, plan, public_key: c.publicKey, sandbox: c.sandbox });
  }

  const paymentId = String(body.payment_id ?? "");
  const { data: own } = await db.from("payments").select("user_id, status").eq("id", paymentId).maybeSingle();
  if (!own || own.user_id !== uid) return json({ ok: false, error: "NOT_FOUND" }, 404);

  if (body.action === "status") return json({ ok: true, status: own.status });
  if (body.action === "verify") {
    const out = await settlePayment(paymentId, String(body.transaction_id ?? ""));
    return json(out, out?.ok ? 200 : 422);
  }
  return json({ ok: false, error: "BAD_ACTION" }, 400);
});
