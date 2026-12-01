# Organizer (`personal_os`)

Локальное desktop + mobile приложение (Flutter) для задач, привычек, целей и дневника здоровья.

## Сборка и публикация релиза на GitHub

Источник автообновлений по умолчанию зафиксирован на `JustMelvv/organizer` ([app_update_service.dart](lib/platform/updates/app_update_service.dart)).

Автоматический релиз (инкремент версии, `flutter analyze`, `flutter test`, сборка Windows Installer `.exe` и Android `.apk`, коммит, тег и публикация в GitHub Releases):

```powershell
.\scripts\release.ps1 -Bump patch
```

Ручная сборка только Windows-установщика:

```powershell
.\installer\build_installer.ps1
```
