import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const html = await readFile(new URL("../index.html", import.meta.url), "utf8");
const syncStart = html.indexOf("Sync = {");
const syncEnd = html.indexOf("\n};\nif(IS_DEV)", syncStart);
assert.ok(syncStart >= 0 && syncEnd > syncStart, "Sync object must be present");
const sync = html.slice(syncStart, syncEnd);
const startSessionAt = sync.indexOf("async startSession()");
const startSessionEnd = sync.indexOf("async checkChangelog()", startSessionAt);
assert.ok(startSessionAt >= 0 && startSessionEnd > startSessionAt, "startSession must be present");
const startSession = sync.slice(startSessionAt, startSessionEnd);

test("cached profile is scoped to the authenticated user", () => {
  assert.match(sync, /profileCacheKey\(\)\s*\{return this\.user\?\.id \? 'altcards-profile-'\+this\.user\.id/);
  assert.match(sync, /readCachedProfile\(\)[\s\S]*?localStorage\.getItem\(key\)/);
  assert.match(sync, /cacheProfile\(profile\)[\s\S]*?localStorage\.setItem\(key/);
  assert.match(sync, /clearProfileCache\(userId=this\.user\?\.id\)[\s\S]*?localStorage\.removeItem\('altcards-profile-'/);
});

test("profile lookup distinguishes server absence from a network failure", () => {
  assert.match(startSession, /data:prof,error:profileError/);
  assert.match(startSession, /if\(profileError\)/);
  assert.match(startSession, /this\.profile=cached/);
  assert.match(startSession, /else\{\s*this\.profile=prof/);
  assert.match(startSession, /else this\.clearProfileCache\(this\.user\.id\)/);
});

test("offline startup uses local state and skips remote download", () => {
  assert.match(startSession, /navigator\.onLine===false/);
  assert.match(startSession, /JSON\.parse\(localStorage\.getItem\('altcards-v1'/);
  assert.match(startSession, /Array\.isArray\(local\.decks\)&&Array\.isArray\(local\.cards\)/);
  assert.match(startSession, /if\(!this\.profileOffline\)await this\.download\(\)/);
  assert.match(startSession, /offlineWorkspaceUnavailable/);
});

test("connectivity restoration retries the profile and state load", () => {
  assert.match(sync, /window\.addEventListener\('online',[\s\S]*?this\.startSession\(\)/);
});

test("offline retry UI and translations exist in Polish, English and Spanish", () => {
  assert.match(html, /function showNicknameModal\(offline = false, missingState = false\)/);
  assert.match(html, /location\.reload\(\)/);
  for (const key of ["nick.offlineTitle", "nick.offlineDesc", "nick.offlineStateDesc", "nick.retry"]) {
    const entry = html.match(new RegExp("'"+key.replaceAll(".","\\.")+"'\\s*:\\{([^}]+)\\}"));
    assert.ok(entry, `missing translation entry: ${key}`);
    for (const locale of ["pl:", "en:", "es:"]) assert.ok(entry[1].includes(locale), `${key} missing ${locale}`);
  }
});

test("nickname writes return a visible error instead of rejecting offline", () => {
  const setNickname = sync.slice(sync.indexOf("async setNickname("), sync.indexOf("async shareDeck("));
  assert.match(setNickname, /try\s*\{/);
  assert.match(setNickname, /catch\(e\)\{return String\(e\?\.message\|\|e\)\}/);
});

test("profile cache is cleared on sign-out and successful account deletion", () => {
  const signOut = sync.slice(sync.indexOf("async signOut()"), sync.indexOf("async executeDeleteAccount()"));
  const deletion = sync.slice(sync.indexOf("async executeDeleteAccount()"));
  assert.match(signOut, /clearProfileCache\(userId\)/);
  assert.match(deletion, /clearProfileCache\(userId\)/);
});
