---
trigger: always_on
---

# Release Build & GitHub Publishing Workflow

When the user asks to create a build ("сделай билд", "собери билд", "новый билд"):
1. Always bump the application version (default `patch`, or `minor` on major feature/UI overhauls), keeping `pubspec.yaml`, `AppUpdateService.currentVersion`, `installer/organizer.iss`, and `windows/runner/Runner.rc` in sync.
2. Build release artifacts for both Windows (Inno Setup installer `.exe` via `installer/build_installer.ps1`) and Android (`flutter build apk --release --split-per-abi` and `flutter build apk --release`).
3. Commit and tag `v<version>`, push `main` and tags to `origin` (`JustMelvv/organizer`), and publish a GitHub Release via `gh release create` attaching the `.exe` and `.apk` assets.
4. Or run `.\scripts\release.ps1` directly (passing `-Bump patch|minor` or `-Version X.Y.Z`).
