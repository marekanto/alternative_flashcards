# alternative_flashcards
alternative_flashcards

## Automatic infrastructure repair

The Issue workflow now has a bounded two-layer recovery path:

1. The application Orchestrator may rebuild source context up to
   `CONTEXT_REBUILD_MAX` times after `need_context`, and retry a product patch
   up to `QA_MAX_ATTEMPTS` times. Transient DeepSeek HTTP/network failures are
   retried separately with bounded backoff (`DEEPSEEK_API_MAX_ATTEMPTS`).
2. If the smoke test or Orchestrator still fails, a separate Maintenance Agent
   may propose a repair only to `agent/orchestrator.py`,
   `agent/context_builder.py`, `agent/deepseek_client.py`,
   `agent/task_refiner.py`, `tests/smoke_test.py`, or the three workflow YAML
   files. It cannot edit `index.html`, product assets, dependencies, security
   validators, reviewer prompts, its own code, or secrets. It must pass a
   second independent model review, smoke tests, Python compilation, workflow
   YAML parsing (when applicable),
   and `git diff --check`. By default, the repair proposal uses `deepseek-flash`
   while the separate reviewer uses `deepseek-v4-pro` with reasoning enabled;
   `DEEPSEEK_REVIEW_MODEL` can override the reviewer model.
3. A maintenance PR is created and merged only after required GitHub checks
   pass. GitHub branch protection and required human approvals are never
   bypassed. The original Issue task is retried once after a successful
   infrastructure merge.
4. If recovery or any required gate fails, the issue is marked `ai-blocked`,
   removed from the active queue, and the queue does not advance.

The manual AI Development workflow also uses the same no-bypass merge policy.
A separate `ci.yml` workflow runs smoke tests, Python compilation, and validation
of every workflow YAML and shell `run` block on PRs targeting `main`. Add the
check **AltCards required quality gates** to the required status checks for `main`;
otherwise GitHub will not treat this CI job as a merge requirement.
The default DeepSeek model is `deepseek-flash`; both workflows set this model
explicitly so the main agent and the infrastructure-repair agent use the same
current API model.


### GitHub setup for unattended PR checks

For fully unattended maintenance and application PR validation, add a repository
secret named `ALT_CARDS_AUTOMATION_TOKEN`. Use a GitHub App installation token
or a fine-grained personal access token scoped to this repository, with only the
permissions required by these workflows: Contents read/write, Checks read,
Commit statuses read, Pull requests read/write, Issues read/write for the Issue
workflow, and Workflows write so a maintenance PR can update
`.github/workflows/*`. Both PR-producing workflows prefer
this secret and fall back to the built-in `GITHUB_TOKEN` when it is absent.

GitHub may require approval before workflows triggered by PRs created with the
built-in `GITHUB_TOKEN` run. Without the optional automation token, required
checks can therefore remain pending and the merge step will fail closed rather
than bypassing checks. Keep the repository setting that allows GitHub Actions to
create pull requests enabled. Do not grant the automation token branch-protection
bypass or administrative permissions. Human-required reviews and branch
protection remain in force.

The repair loop runs only after the workflow has started and checked out the
repository. Invalid workflow YAML, GitHub-hosted runner startup failures, checkout
failures, missing secrets, and permission failures cannot be repaired from inside
that same run; they require manual or out-of-band intervention.

## Android and iOS app (Capacitor)

The existing `index.html` remains the source of truth and GitHub Pages continues to use it directly. The native build creates a generated `www/` copy and replaces only the Supabase CDN script tag in that copy with a locally bundled, version-pinned Supabase client. The root `index.html` and its current web behavior are not rewritten.

### Prerequisites

- Node.js 22 or newer and npm.
- Android builds: Android Studio and the Android SDK.
- iOS builds: macOS, Xcode and the iOS SDK. iOS native projects cannot be built on Windows or Linux.

### First-time setup

Install the exact dependency graph recorded in the committed lockfile, then build and test the shared mobile web bundle:

```bash
npm ci
npm run build:mobile
npm run test:mobile-build
```

The Android native project is already committed. Do not run `npx cap add android` again. After changing `index.html` or the Supabase bundle entry point, rebuild and sync the shared source into the Android project:

```bash
npm run cap:sync
./android/gradlew --no-daemon -p android assembleDebug
```

The debug APK is written to `android/app/build/outputs/apk/debug/app-debug.apk`.

The iOS native project is also committed under `ios/`. It uses Swift Package Manager; the resolved Capacitor package versions are recorded in `ios/App/App.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`. Do not run `npx cap add ios` again. On macOS with Xcode 26 or newer, sync the shared source and open the project:

```bash
npm ci
npm run cap:sync
npm run cap:open:ios
```

A repeatable unsigned iOS Simulator build from the repository root:

```bash
xcodebuild \
  -project ios/App/App.xcodeproj \
  -scheme App \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath ios/build \
  CODE_SIGNING_ALLOWED=NO \
  build
```

The simulator app is written to `ios/build/Build/Products/Debug-iphonesimulator/App.app`. To install and launch on a booted simulator, use `xcrun simctl install <DEVICE_UDID> ios/build/Build/Products/Debug-iphonesimulator/App.app` and `xcrun simctl launch <DEVICE_UDID> com.marekanto.altcards`.

Or run on a connected device/emulator:

```bash
npm run cap:run:android
# On macOS with a configured iOS simulator/device:
npm run cap:run:ios
```

The `www/` folder and copied `android/app/src/main/assets/public/` and `ios/App/App/public/` assets are generated and must not be edited manually. Root `index.html` is the only editable application source for web, Android and iOS. Run `npm run cap:sync` after changing `index.html` or the Supabase bundle entry point. Both native project source folders are committed; do not commit signing keys, provisioning profiles, local SDK files, generated web copies or build output.

The package versions are intentionally pinned to exact versions and the generated `package-lock.json` is committed. Use `npm ci` for reproducible installs; do not upgrade Capacitor or Supabase versions without a dedicated compatibility check.

The Android project was built and launched in an Android API 36 emulator by CI. The iOS project was built with Xcode 26.3 on a macOS 15.8.2 runner and installed/launched in an iPhone 16 Pro simulator. These are simulator smoke tests only: deeper functional checks and physical-device verification on Android and iPhone remain pending. The app ID/bundle ID `com.marekanto.altcards` is provisional and must be owner-confirmed before store submission. Default Capacitor launcher/splash assets are placeholders, not approved store artwork. See Issues #122–#124.

## Product direction and roadmap

The canonical product vision, priorities, implementation phases, current GitHub backlog and instructions for AI/human contributors are documented in [`docs/PRODUCT_ROADMAP.md`](docs/PRODUCT_ROADMAP.md). Read it together with [`docs/PROJECT_CONTEXT.md`](docs/PROJECT_CONTEXT.md) before planning or implementing product changes.
