#!/usr/bin/env bash
# capture-screens.sh — серия снимков окон macOS (для раннера GitHub Actions или своего Mac).
# Только запускает приложения и делает снимки; настройки системы не меняет. Завершает ТОЛЬКО приложения, которые сам открыл.
# На личном Mac потребует разрешение «Запись экрана» для Terminal; на личном Mac закройте личные окна заранее.
# Не проверялся на раннере до первого запуска; панели настроек по URL-схеме зависят от версии [ПРОВЕРИТЬ].
# Использование: bash labs/macos/capture-screens.sh [каталог_для_снимков]
set -uo pipefail

out="${1:-shots}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"

# Необязательные режимы интерфейса (ТОЛЬКО для одноразового раннера: меняют пользовательские настройки языка/темы, в конце возвращаются):
#   CAPTURE_LANG=ru  — русский интерфейс приложений, запущенных после этого
#   CAPTURE_DARK=1   — тёмная тема (применение к уже работающей сессии не гарантируется [ПРОВЕРИТЬ])
restore_defaults() {
  [ -n "${CAPTURE_LANG:-}" ] && { defaults delete -g AppleLanguages 2>/dev/null || true; defaults delete -g AppleLocale 2>/dev/null || true; }
  [ -n "${CAPTURE_DARK:-}" ] && { defaults delete -g AppleInterfaceStyle 2>/dev/null || true; }
}
trap restore_defaults EXIT
if [ -n "${CAPTURE_LANG:-}" ]; then
  defaults write -g AppleLanguages -array "$CAPTURE_LANG"
  defaults write -g AppleLocale -string "${CAPTURE_LANG}_$(printf '%s' "$CAPTURE_LANG" | tr '[:lower:]' '[:upper:]')"
fi
[ -n "${CAPTURE_DARK:-}" ] && defaults write -g AppleInterfaceStyle -string Dark

shot() { # shot ИМЯ [пауза_секунд]
  sleep "${2:-5}"
  screencapture -x "$out/$1.png" 2>/dev/null || echo "не удалось снять $1"
}
quit_app() { pkill -x "$1" 2>/dev/null || true; sleep 1; }
open_app() { open -a "$1" 2>/dev/null || echo "не удалось открыть $1"; }

shot 01-desktop 2

# Terminal с выводом безопасных команд
cat > "$out/demo.command" <<'EOF'
#!/bin/bash
clear
echo '$ sw_vers';                      sw_vers
echo; echo '$ uname -srm';             uname -srm
echo; echo '$ df -h /';                df -h /
echo; echo '$ ps -o pid,ppid,comm -p 1'; ps -o pid,ppid,comm -p 1
echo; echo '$ diskutil list | head -14'; diskutil list | head -14
echo; echo '$ spctl --status';         spctl --status
sleep 600
EOF
chmod +x "$out/demo.command"
open -a Terminal "$out/demo.command" 2>/dev/null || echo "не удалось открыть Terminal"
shot 02-terminal-commands 8
quit_app Terminal

# Попытка вызвать настоящий запрос разрешения (TCC): обращение из Terminal к защищённым папкам пользователя.
# На раннере запрос может не появиться (разрешения могут быть заданы заранее) — тогда снимок покажет только вывод.
cat > "$out/tcc.command" <<'EOF'
#!/bin/bash
clear
echo '$ ls ~/Documents ~/Desktop ~/Downloads'
ls ~/Documents ~/Desktop ~/Downloads
echo "код возврата: $?"
sleep 600
EOF
chmod +x "$out/tcc.command"
open -a Terminal "$out/tcc.command" 2>/dev/null || echo "не удалось открыть Terminal"
shot 02b-terminal-tcc-attempt 10
quit_app Terminal

open_app "Activity Monitor"; shot 03-activity-monitor 6; quit_app "Activity Monitor"
open_app "Disk Utility";     shot 04-disk-utility 6;     quit_app "Disk Utility"
open_app "Console";          shot 05-console 8;          quit_app "Console"
open_app "System Information"; shot 06-system-information 8; quit_app "System Information"

open /Applications 2>/dev/null; shot 07-finder-applications 4

# Панели настроек (идентификаторы зависят от версии macOS)
for pane in \
  "08-settings-about|x-apple.systempreferences:com.apple.SystemProfiler.AboutExtension" \
  "09-settings-network|x-apple.systempreferences:com.apple.Network-Settings.extension" \
  "10-settings-software-update|x-apple.systempreferences:com.apple.Software-Update-Settings.extension" \
  "11-settings-storage|x-apple.systempreferences:com.apple.settings.Storage" \
  "12-settings-privacy|x-apple.systempreferences:com.apple.preference.security?Privacy"; do
  name="${pane%%|*}"; url="${pane#*|}"
  open "$url" 2>/dev/null || echo "не удалось открыть $url"
  shot "$name" 6
done
quit_app "System Settings"
quit_app "System Preferences"

# Дополнительные панели настроек (идентификаторы зависят от версии [ПРОВЕРИТЬ])
for pane in \
  "13-settings-login-items|x-apple.systempreferences:com.apple.LoginItems-Settings.extension" \
  "14-settings-users-groups|x-apple.systempreferences:com.apple.Users-Groups-Settings.extension" \
  "15-settings-time-machine|x-apple.systempreferences:com.apple.Time-Machine-Settings.extension" \
  "16-settings-sharing|x-apple.systempreferences:com.apple.Sharing-Settings.extension" \
  "17-settings-profiles|x-apple.systempreferences:com.apple.Profiles-Settings.extension" \
  "18-settings-privacy-security|x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"; do
  name="${pane%%|*}"; url="${pane#*|}"
  open "$url" 2>/dev/null || echo "не удалось открыть $url"
  shot "$name" 6
done
quit_app "System Settings"

open_app "Keychain Access"; shot 19-keychain-access 6; quit_app "Keychain Access"
open_app "Script Editor";   shot 20-script-editor 6;   quit_app "Script Editor"
open_app "Shortcuts";       shot 21-shortcuts 6;       quit_app "Shortcuts"
open_app "Xcode";           shot 22-xcode 12;          quit_app "Xcode"

# Диалог Gatekeeper: собственное безвредное неподписанное приложение с атрибутом карантина (создаётся и удаляется здесь).
# ВНИМАНИЕ: этот блок и блоки DMG/PKG ниже предназначены для одноразового раннера; на личном Mac запускайте скрипт только осознанно.
app="$out/DemoApp.app"
mkdir -p "$app/Contents/MacOS"
printf '#!/bin/bash\nexit 0\n' > "$app/Contents/MacOS/DemoApp"
chmod +x "$app/Contents/MacOS/DemoApp"
cat > "$app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>DemoApp</string>
<key>CFBundleIdentifier</key><string>com.example.demoapp</string>
<key>CFBundleName</key><string>DemoApp</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
EOF
xattr -w com.apple.quarantine "0083;$(printf '%x' "$(date +%s)");Safari;" "$app" 2>/dev/null || echo "не удалось поставить карантин"
open "$app" 2>/dev/null || echo "не удалось открыть DemoApp"
shot 23-gatekeeper-dialog 8
pkill -x DemoApp 2>/dev/null || true
rm -rf "$app"

# DMG: образ диска с папкой, окно смонтированного тома
mkdir -p "$out/dmgsrc" && echo "demo" > "$out/dmgsrc/readme.txt"
if hdiutil create -quiet -volname DemoVolume -srcfolder "$out/dmgsrc" -ov "$out/demo.dmg" 2>/dev/null; then
  hdiutil attach -quiet "$out/demo.dmg" 2>/dev/null && open /Volumes/DemoVolume 2>/dev/null
  shot 24-dmg-mounted 6
  hdiutil detach -quiet /Volumes/DemoVolume 2>/dev/null || true
fi
rm -rf "$out/dmgsrc" "$out/demo.dmg"

# PKG: пустой пакет и окно установщика (установка НЕ выполняется)
if pkgbuild --nopayload --identifier com.example.demo --version 1.0 "$out/demo.pkg" >/dev/null 2>&1; then
  open "$out/demo.pkg" 2>/dev/null || echo "не удалось открыть pkg"
  shot 25-pkg-installer 8
  quit_app Installer
fi
rm -f "$out/demo.pkg" "$out"/*.command
ls -l "$out"
