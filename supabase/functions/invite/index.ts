// GET /functions/v1/invite?c=CODE  — the referral link people share.
// Android: opens DRAMANI with the code if installed, otherwise downloads the APK.
import { admin } from "../_shared/common.ts";

Deno.serve(async (req) => {
  const url = new URL(req.url);
  const code = (url.searchParams.get("c") ?? "").toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 12);
  const { data } = await admin().from("app_settings").select("value").eq("key", "apk_url").maybeSingle();
  const apk = String(data?.value ?? "") || "https://github.com/christianlk/dramani";
  const ua = req.headers.get("user-agent") ?? "";
  let target = apk;
  if (/android/i.test(ua)) {
    target = `intent://invite?c=${code}#Intent;scheme=dramani;package=com.dramani.app;S.browser_fallback_url=${encodeURIComponent(apk)};end`;
  } else if (/iphone|ipad/i.test(ua)) {
    target = `dramani://invite?c=${code}`;
  }
  return new Response(null, { status: 302, headers: { Location: target, "Cache-Control": "no-store" } });
});
