import assert from "node:assert/strict";
import { readFile, stat } from "node:fs/promises";
import test from "node:test";

const html = await readFile(new URL("../www/index.html", import.meta.url), "utf8");
const config = JSON.parse(
  await readFile(new URL("../capacitor.config.json", import.meta.url), "utf8"),
);
const bundlePath = new URL("../www/assets/supabase.js", import.meta.url);
const bundle = await readFile(bundlePath, "utf8");
const nativeAuthBundlePath = new URL("../www/assets/native-auth.js", import.meta.url);
const nativeAuthBundle = await readFile(nativeAuthBundlePath, "utf8");
const noticeSource = await readFile(new URL("../dsa-notice.html", import.meta.url), "utf8");
const noticeHtml = await readFile(new URL("../www/dsa-notice.html", import.meta.url), "utf8");

test("Capacitor points to the generated web directory", () => {
  assert.equal(config.webDir, "www");
  assert.equal(config.appName, "AltCards");
  assert.match(config.appId, /^[a-zA-Z][a-zA-Z0-9]*(\.[a-zA-Z][a-zA-Z0-9]*)+$/);
});

test("mobile HTML loads the locally bundled Supabase client", () => {
  assert.match(html, /<script src="\.\/assets\/supabase\.js"><\/script>/);
  assert.doesNotMatch(html, /cdn\.jsdelivr\.net\/npm\/@supabase\/supabase-js/);
});

test("Supabase bundle is present and exposes the legacy global API", async () => {
  const bundleStats = await stat(bundlePath);
  assert.ok(bundleStats.size > 100_000, "Supabase bundle unexpectedly small");
  assert.match(bundle, /supabase/);
  assert.match(bundle, /createClient/);
});


test("Capacitor build bundles the native auth deep-link bridge", async () => {
  const bundleStats = await stat(nativeAuthBundlePath);
  assert.ok(bundleStats.size > 1_000, "Native auth plugin bundle unexpectedly small");
  assert.ok(html.includes("addListener('appUrlOpen'"));
  assert.match(nativeAuthBundle, /getLaunchUrl/);
  assert.match(html, /<script src="\.\/assets\/native-auth\.js"><\/script>/);
  assert.doesNotMatch(html, /ALT_CARDS_NATIVE_AUTH_PLUGIN/);
});

test("Capacitor build includes the standalone DSA notice page without modifying it", () => {
  assert.equal(noticeHtml, noticeSource);
  assert.match(noticeHtml, /id="dsa-form"/);
  assert.match(html, /href="\.\/dsa-notice\.html"/);
});
