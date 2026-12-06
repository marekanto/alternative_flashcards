import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const app = await readFile(new URL("../index.html", import.meta.url), "utf8");
const notice = await readFile(new URL("../dsa-notice.html", import.meta.url), "utf8");
const build = await readFile(new URL("../scripts/build-mobile.mjs", import.meta.url), "utf8");

test("the formal notice page is public and linked from the app feedback dialog", () => {
  assert.match(app, /href="\.\/dsa-notice\.html"/);
  assert.match(app, /data-nav="dsaNotice"/);
  assert.match(notice, /<form id="dsa-form">/);
  assert.doesNotMatch(notice, /supabase|Sync\.user|showLogin/i);
});

test("the notice form collects the Article 16(2) information", () => {
  for (const field of [
    'name="content_location"',
    'name="illegal_content_explanation"',
    'name="name"',
    'name="email"',
    'name="good_faith"',
    'name="statutory_contact_exception"',
  ]) assert.ok(notice.includes(field), "missing required notice field: " + field);
  assert.match(notice, /nameInput\.required = !useException/);
  assert.match(notice, /emailInput\.required = !useException/);
  assert.match(notice, /nameInput\.disabled = useException/);
  assert.match(notice, /emailInput\.disabled = useException/);
  assert.match(notice, /Articles 3–7 of Directive 2011\/93\/EU/);
  assert.match(notice, /Article 16\(2\)\(c\) DSA/);
  assert.doesNotMatch(notice, /Article 16\(2\)\(b\) DSA/);
  assert.match(notice, /art\. 16 ust\. 2 lit\. c DSA/);
  assert.doesNotMatch(notice, /art\. 16 ust\. 2 lit\. b DSA/);
  assert.match(notice, /artículo 16\(2\)\(c\) del DSA/);
  assert.doesNotMatch(notice, /artículo 16\(2\)\(b\) del DSA/);
  assert.match(notice, /good-faith belief/i);
});

test("the notice is submitted to the existing Web3Forms endpoint with a manual-receipt disclosure", () => {
  assert.match(notice, /https:\/\/api\.web3forms\.com\/submit/);
  assert.match(notice, /WEB3FORMS_ACCESS_KEY/);
  assert.match(notice, /new FormData\(form\)/);
  assert.match(notice, /if\(!response\.ok \|\| !result\.success\)/);
  assert.match(notice, /on-screen message is not an email receipt/i);
  assert.match(notice, /no more than 14 calendar days/i);
  assert.match(notice, /not a statutory DSA deadline/i);
  assert.match(notice, /without undue delay/i);
  assert.match(notice, /urgent/i);
});

test("Polish, English and Spanish translations are present for core form fields", () => {
  for (const key of ["title:", "locationLabel:", "explanationLabel:", "nameLabel:", "emailLabel:", "goodFaithLabel:", "success:", "error:"]) {
    assert.ok((notice.match(new RegExp(key.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "g")) || []).length >= 3, key + " must be translated in all three languages");
  }
  assert.match(notice, /\bpl:/);
  assert.match(notice, /\ben:/);
  assert.match(notice, /\bes:/);
});

test("the mobile build copies the separate legal notice page into Capacitor assets", () => {
  assert.match(build, /readFile\(resolve\(root, "dsa-notice\.html"\)/);
  assert.match(build, /writeFile\(resolve\(outputDir, "dsa-notice\.html"\)/);
});
