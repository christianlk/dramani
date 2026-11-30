// POST /functions/v1/kkiapay-webhook — URL to paste in the Kkiapay dashboard (Webhooks).
// Header x-kkiapay-secret must equal KKIAPAY_WEBHOOK_SECRET; the transaction is still re-checked with Kkiapay.
import { json, safeEqual, settlePayment } from "../_shared/common.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "METHOD" }, 405);
  if (!safeEqual(req.headers.get("x-kkiapay-secret"), Deno.env.get("KKIAPAY_WEBHOOK_SECRET") ?? "")) {
    return json({ error: "INVALID_SIGNATURE" }, 401);
  }
  const p = await req.json().catch(() => ({}));
  const tx = String(p.transactionId ?? ""), pay = String(p.partnerId ?? "");
  if (!tx || !pay) return json({ ok: true, ignored: true });
  const out = await settlePayment(pay, tx);
  console.log("webhook", pay, tx, JSON.stringify(out));
  return json({ ok: !!out?.ok });
});
