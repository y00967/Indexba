const origin = process.env.SITE_URL || "https://indexba.vercel.app";
const checks = [];
const fail = (message) => { console.error("FAIL:", message); process.exitCode = 1; };
const pass = (message) => { console.log("PASS:", message); };
async function get(path) {
  const url = new URL(path, origin);
  const response = await fetch(url, { redirect: "follow" });
  if (!response.ok) throw new Error(`${url.pathname} returned HTTP ${response.status}`);
  return { response, text: await response.text() };
}
try {
  if (!origin.startsWith("https://")) throw new Error("SITE_URL must use HTTPS");
  const { text: html } = await get("/");
  if (!/<link[^>]+rel=["']manifest["'][^>]+href=["']\/manifest\.json["']/i.test(html) &&
      !/<link[^>]+href=["']\/manifest\.json["'][^>]+rel=["']manifest["']/i.test(html)) {
    throw new Error("Home page does not link /manifest.json");
  }
  pass("Home page is reachable over HTTPS and links the web manifest");
  const { text: rawManifest } = await get("/manifest.json");
  const manifest = JSON.parse(rawManifest);
  for (const field of ["name", "short_name", "start_url", "scope", "display", "icons"]) {
    if (!manifest[field]) throw new Error(`Web manifest is missing required field: ${field}`);
  }
  if (manifest.display !== "standalone" && manifest.display !== "fullscreen" && manifest.display !== "minimal-ui") {
    throw new Error("Web manifest display mode is not installable");
  }
  if (!Array.isArray(manifest.icons) || manifest.icons.length === 0) throw new Error("Web manifest has no icons");
  pass("Web manifest is valid JSON and has required installability fields");
  for (const icon of manifest.icons) {
    const url = new URL(icon.src, origin);
    const response = await fetch(url);
    if (!response.ok) throw new Error(`Icon ${icon.src} returned HTTP ${response.status}`);
  }
  pass("All declared manifest icons are reachable");
  const { response: sw } = await get("/sw.js");
  if (!sw.headers.get("content-type")?.includes("javascript")) {
    console.warn("WARN: /sw.js is reachable but its Content-Type is not JavaScript");
  } else pass("Service worker file is reachable");
  const { text: twaRaw } = await get("/twa-manifest.json");
  const twa = JSON.parse(twaRaw);
  if (twa.packageId !== "com.mstchrk.app") throw new Error("Unexpected Android package ID in twa-manifest.json");
  if (twa.host !== new URL(origin).host) throw new Error("TWA host does not match SITE_URL host");
  pass("TWA configuration matches the production host and package ID");
  try {
    const { text: linksRaw } = await get("/.well-known/assetlinks.json");
    const links = JSON.parse(linksRaw);
    if (!Array.isArray(links) || !links.some(x => x.target?.package_name === twa.packageId)) {
      console.warn("WARN: assetlinks.json exists but does not contain the TWA package ID");
    } else pass("Digital Asset Links includes the TWA package ID");
  } catch {
    console.warn("WARN: Digital Asset Links is not published yet; a signed TWA will not open in verified full-screen mode");
  }
} catch (error) {
  fail(error.message || String(error));
}
