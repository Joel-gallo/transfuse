// https://transfuseapp.com/latest tells Transfuse the newest version, and counts the checks.
// It adds one to a number for the day. It doesn't store or log addresses, and it can't tell two apps apart.
const LATEST = "https://github.com/s-kris/transfuse/releases/latest";

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    if (url.pathname !== "/latest" || request.method !== "GET") return new Response("Not found\n", { status: 404 });
    const version = url.searchParams.get("version") ?? "";
    const system = url.searchParams.get("system") ?? "";
    const first = url.searchParams.get("first") ?? "";
    if (/^\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(version) && ["mac", "windows", "linux"].includes(system) && ["day", "week", "month"].includes(first)) {
      ctx.waitUntil(count(env, version, system, first));
    }
    const newest = await latest(ctx);
    if (!newest) return new Response("Try again later\n", { status: 503 });
    return new Response(newest + "\n", { headers: { "content-type": "text/plain", "cache-control": "no-store" } });
  },
};

async function count(env, version, system, first) {
  const day = new Date().toISOString().slice(0, 10);
  await env.DB.prepare(
    "INSERT INTO checks VALUES (?, ?, ?, ?, 1) ON CONFLICT DO UPDATE SET n = n + 1",
  ).bind(day, version, system, first).run();
}

// GitHub's page of the latest release redirects to its version. Its answer is kept for ten minutes.
async function latest(ctx) {
  const kept = await caches.default.match(LATEST);
  if (kept) return kept.text();
  const reply = await fetch(LATEST, { redirect: "manual", headers: { "user-agent": "transfuse-updates" } });
  const version = /\/tag\/v(\d+\.\d+\.\d+)$/.exec(reply.headers.get("location") ?? "")?.[1];
  if (version) ctx.waitUntil(caches.default.put(LATEST, new Response(version, { headers: { "cache-control": "max-age=600" } })));
  return version;
}
