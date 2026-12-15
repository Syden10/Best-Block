---
name: verify
description: Build Best Block for iOS and macOS, run the BestBlockKit tests and check the web extension's JavaScript. Use before reporting any code change as done, after moving or adding files, or when the user asks to build, test or check the project.
---

# Verify Best Block

Run from the repository root. Stop at the first failure, fix it, and rerun that step.

1. **Regenerate the project** (needed whenever files were added, moved or `project.yml` changed):
   ```bash
   xcodegen generate
   ```
2. **Package tests.** If the change touched rules, lists, `RuleAssembler`, `RuleCompiler`,
   `RuleOptimizer` or `FilterListStore`, run everything (about 40 s):
   ```bash
   cd Packages/BestBlockKit && swift test
   ```
   Otherwise the fast subset is enough: `swift test --skip realLists`.
3. **Both apps** (run in the background; each takes a minute or two). Use Xcode's default
   DerivedData: never pass `-derivedDataPath` or create `build/`.
   ```bash
   xcodebuild -project BestBlock.xcodeproj -scheme BestBlock-macOS -destination 'generic/platform=macOS' -skipPackagePluginValidation CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E '^/.*(error|warning):|\*\* BUILD' | grep -v /checkouts/ | sort -u
   xcodebuild -project BestBlock.xcodeproj -scheme BestBlock-iOS -destination 'generic/platform=iOS' -skipPackagePluginValidation CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E '^/.*(error|warning):|\*\* BUILD' | grep -v /checkouts/ | sort -u
   ```
   Treat new warnings in our code (not `/checkouts/`) as failures.
4. **JavaScript**:
   ```bash
   for f in Extensions/WebExtension/Resources/*.js Extensions/WebExtension/Resources/popup/*.js; do node --check "$f" || exit 1; done
   ```
5. **Size check** (optional, when resources changed): the macOS Release app should stay around
   15 MB. `du -sh` the `.app` under `~/Library/Developer/Xcode/DerivedData/BestBlock-*/Build/Products/Release/`.

Report what ran and the result of each step. Say plainly if a step was skipped.
