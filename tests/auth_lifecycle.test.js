import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const root = new URL("../", import.meta.url);
const read = (path) => readFile(new URL(path, root), "utf8");

const [html, packageJsonText, lockText, androidManifest, iosPlist, buildScript, bridge] =
  await Promise.all([
    read("index.html"),
    read("package.json"),
    read("package-lock.json"),
    read("android/app/src/main/AndroidManifest.xml"),
    read("ios/App/App/Info.plist"),
    read("scripts/build-mobile.mjs"),
    read("src/capacitor-app-global.js"),
  ]);

const packageJson = JSON.parse(packageJsonText);
const lock = JSON.parse(lockText);

test("Supabase client uses PKCE with manual callback exchange", () => {
  assert.match(html, /flowType:'pkce'/);
  assert.match(html, /detectSessionInUrl:false/);
  assert.match(html, /exchangeCodeForSession\(code\)/);
  assert.match(html, /processWebAuthRedirect/);
  assert.match(html, /new URLSearchParams\(parsed\.hash\.replace/);
  assert.match(html, /queueMicrotask\(async\(\)=>/);
  assert.match(html, /getAuthRedirectUrl=\(\)=>isNativeAuthRuntime\(\)\?NATIVE_AUTH_CALLBACK_URL/);
});

test("signup and password recovery use the same verified return destination", () => {
  assert.match(html, /EMAIL_CONFIRMATION_REDIRECT_ENABLED=false/);
  assert.match(html, /EMAIL_CONFIRMATION_REDIRECT_ENABLED\?\{options:\{emailRedirectTo:getAuthRedirectUrl\(\)\}\}:\{\}/);
  assert.match(html, /resetPasswordForEmail\(e,\{redirectTo:getAuthRedirectUrl\(\)\}\)/);
  assert.match(html, /updateUser\(\{password\}\)/);
  assert.match(html, /event==='PASSWORD_RECOVERY'/);
  assert.match(html, /auth\.emailConfirmed/);
});

test("native callback is allowlisted by the app and PKCE code is validated before exchange", () => {
  assert.match(html, /parsed\.protocol==='altcards:'/);
  assert.match(html, /parsed\.hostname==='auth'/);
  assert.ok(html.includes("parsed.pathname==='/callback'"));
  assert.match(html, /_processedAuthCodes\.has\(code\)/);
  assert.match(html, /addListener\('appUrlOpen'/);
  assert.match(html, /getLaunchUrl\(\)/);
  assert.match(androidManifest, /android:scheme="altcards" android:host="auth" android:path="\/callback"/);
  assert.match(iosPlist, /<string>altcards<\/string>/);
});

test("Capacitor App plugin is pinned and included in the lockfile", () => {
  assert.equal(packageJson.dependencies["@capacitor/app"], "8.1.2");
  assert.equal(lock.packages[""].dependencies["@capacitor/app"], "8.1.2");
  assert.equal(lock.packages["node_modules/@capacitor/app"].version, "8.1.2");
  assert.equal(
    lock.packages["node_modules/@capacitor/app"].integrity,
    "sha512-uKBlsrXH0IdvUn69e/KKYbZ32A06pcrUdG8LWuZ/6y33YMXZXLEEdNSwl+jKS/SrsTWqnePs8EqSWaiQM3mUGA==",
  );
});

test("native bridge bundle is built only into the Capacitor output", () => {
  assert.match(bridge, /from "@capacitor\/app"/);
  assert.match(bridge, /Capacitor\.isNativePlatform\(\)/);
  assert.match(buildScript, /ALT_CARDS_NATIVE_AUTH_PLUGIN/);
  assert.match(buildScript, /native-auth\.js/);
  assert.match(html, /ALT_CARDS_NATIVE_AUTH_PLUGIN/);
});

test("email delivery and production Auth settings remain owner-controlled", () => {
  assert.doesNotMatch(html, /smtp|brevo|smtp2go/i);
  assert.match(html, /getAuthRedirectUrl/);
});
