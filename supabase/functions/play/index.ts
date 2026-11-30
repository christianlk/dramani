// POST /functions/v1/play { episode_id }  header x-device-hash
// Checks device binding + access (20% free / subscription), records the view, pays the creator
// (200 FCFA once per new paying subscriber) and returns a short-lived signed video URL.
import { admin, cors, json, requireUser } from "../_shared/common.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  const uid = await requireUser(req);
  if (!uid) return json({ ok: false, error: "UNAUTHORIZED" }, 401);
  const device = req.headers.get("x-device-hash") ?? "";
  const { episode_id } = await req.json().catch(() => ({}));
  const db = admin();
  const { data: devOk } = await db.rpc("device_ok", { p_user: uid, p_hash: device });
  if (!devOk) return json({ ok: false, error: "DEVICE_NOT_ALLOWED" }, 403);
  const { data: r, error } = await db.rpc("record_view", { p_user: uid, p_episode: String(episode_id ?? "") });
  if (error) return json({ ok: false, error: error.message }, 500);
  if (!r?.ok) return json(r, r?.error === "SUBSCRIPTION_REQUIRED" ? 402 : 404);
  const { data: signed, error: e2 } = await db.storage.from("videos").createSignedUrl(r.video_path, 3 * 3600);
  if (e2 || !signed) return json({ ok: false, error: "VIDEO_MISSING" }, 404);
  return json({ ok: true, url: signed.signedUrl, free: r.free });
});
