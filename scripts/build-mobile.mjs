import { build } from "esbuild";
import { mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const sourceHtmlPath = resolve(root, "index.html");
const outputDir = resolve(root, "www");
const outputAssetsDir = resolve(outputDir, "assets");
const cdnScriptTag =
  '<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2"></script>';
const localScriptTag = '<script src="./assets/supabase.js"></script>';
const nativeAuthMarker = '<!-- ALT_CARDS_NATIVE_AUTH_PLUGIN -->';

const sourceHtml = await readFile(sourceHtmlPath, "utf8");
const occurrences = sourceHtml.split(cdnScriptTag).length - 1;

if (occurrences !== 1) {
  throw new Error(
    `Expected exactly one Supabase CDN script tag in index.html; found ${occurrences}. Update the mobile build transformation deliberately.`,
  );
}

await rm(outputDir, { recursive: true, force: true });
await mkdir(outputAssetsDir, { recursive: true });

await build({
  entryPoints: [resolve(root, "src/supabase-global.js")],
  outfile: resolve(outputAssetsDir, "supabase.js"),
  bundle: true,
  format: "iife",
  platform: "browser",
  target: ["es2020"],
  minify: true,
  legalComments: "none",
});

const nativeMarkerOccurrences = sourceHtml.split(nativeAuthMarker).length - 1;
if (nativeMarkerOccurrences !== 1) {
  throw new Error(
    `Expected exactly one native-auth plugin marker in index.html; found ${nativeMarkerOccurrences}. Update the mobile build transformation deliberately.`,
  );
}

await build({
  entryPoints: [resolve(root, "src/capacitor-app-global.js")],
  outfile: resolve(outputAssetsDir, "native-auth.js"),
  bundle: true,
  format: "iife",
  platform: "browser",
  target: ["es2020"],
  minify: true,
  legalComments: "none",
});

const mobileHtml = sourceHtml
  .replace(cdnScriptTag, localScriptTag)
  .replace(nativeAuthMarker, '<script src="./assets/native-auth.js"></script>');
await writeFile(resolve(outputDir, "index.html"), mobileHtml, "utf8");

const noticeHtml = await readFile(resolve(root, "dsa-notice.html"), "utf8");
await writeFile(resolve(outputDir, "dsa-notice.html"), noticeHtml, "utf8");

console.log("Mobile web assets generated in ./www");
