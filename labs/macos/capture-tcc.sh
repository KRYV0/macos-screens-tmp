#!/usr/bin/env bash
# capture-tcc.sh — запросы TCC и Automation (отдельно от capture-tcc.sh) для одноразового раннера GitHub Actions (виртуальная машина Apple).
# Цель: то, что не вышло в capture-screens.sh — запрос TCC, тёмная тема, Setup Assistant, Touch ID, FileVault,
# запрос Automation, диалоги osascript, больше панелей настроек, Terminal с man/top/sudo.
# ТОЛЬКО для одноразового раннера: меняет настройки (тема, сброс TCC для своего демо-приложения).
# Совместимо с bash 3.2. Каждая команда ограничена по времени. Использование: bash capture-tcc.sh [каталог] ; DARK=1 — тёмная тема.
set -uo pipefail
out="${1:-tcc}"; mkdir -p "$out"; out="$(cd "$out" && pwd)"
log="$out/tcc-log.txt"; : > "$log"
say() { printf '%s %s\n' "$(date +%T)" "$*" >> "$log"; }

tmo() { local s="$1"; shift; perl -e '$s=shift; $p=fork; if(!$p){setpgrp(0,0); exec @ARGV; exit 127} $SIG{ALRM}=sub{kill "KILL",-$p; kill "KILL",$p; waitpid($p,0); exit 124}; alarm $s; waitpid($p,0); $r=$?>>8; exit $r' "$s" "$@" </dev/null >> "$log" 2>&1; }
shot() { sleep "${2:-5}"; tmo 30 screencapture -x "$out/$1.png"; say "снято $1"; }
quit_app() { pkill -x "$1" 2>/dev/null || true; sleep 1; }

if [ -n "${CAPTURE_LANG:-}" ]; then
  defaults write -g AppleLanguages -array "$CAPTURE_LANG"
  defaults write -g AppleLocale -string "${CAPTURE_LANG}_$(printf '%s' "$CAPTURE_LANG" | tr '[:lower:]' '[:upper:]')"
fi
if [ "${DARK:-}" = "1" ]; then
  say "тёмная тема: defaults + osascript + перезапуск оболочки"
  defaults write -g AppleInterfaceStyle -string Dark
  tmo 20 osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
  killall Dock SystemUIServer Finder 2>/dev/null || true
  sleep 6
  say "AppleInterfaceStyle=$(defaults read -g AppleInterfaceStyle 2>&1)"
fi

shot 01-desktop 3

# --- Automation: osascript просит управлять System Events (запрос появляется у агента раннера) ---
tmo 20 osascript -e 'tell application "System Events" to get name of every process'
shot 35-automation-system-events 8

# --- Запросы TCC от демо-приложения (Swift) ---
tcc="$out/tccdemo"; mkdir -p "$tcc"
if command -v xcrun >/dev/null 2>&1 && xcrun --find swiftc >/dev/null 2>&1; then
  cat > "$tcc/main.swift" <<'EOF'
import Foundation
import Contacts
import AVFoundation
import EventKit
import AppKit

let what = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "contacts"
let app = NSApplication.shared
app.setActivationPolicy(.regular)
app.activate(ignoringOtherApps: true)
switch what {
case "contacts":
    CNContactStore().requestAccess(for: .contacts) { ok, _ in print("contacts", ok) }
case "camera":
    AVCaptureDevice.requestAccess(for: .video) { ok in print("camera", ok) }
case "microphone":
    AVCaptureDevice.requestAccess(for: .audio) { ok in print("microphone", ok) }
case "calendar":
    EKEventStore().requestFullAccessToEvents { ok, _ in print("calendar", ok) }
case "reminders":
    EKEventStore().requestFullAccessToReminders { ok, _ in print("reminders", ok) }
default: break
}
DispatchQueue.main.asyncAfter(deadline: .now() + 25) { exit(0) }
app.run()
EOF
  app="$tcc/TCCDemo.app"; mkdir -p "$app/Contents/MacOS"
  cat > "$app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>TCCDemo</string>
<key>CFBundleIdentifier</key><string>com.example.tccdemo</string>
<key>CFBundleName</key><string>TCCDemo</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSContactsUsageDescription</key><string>Демонстрация запроса доступа к контактам.</string>
<key>NSCameraUsageDescription</key><string>Демонстрация запроса доступа к камере.</string>
<key>NSMicrophoneUsageDescription</key><string>Демонстрация запроса доступа к микрофону.</string>
<key>NSCalendarsUsageDescription</key><string>Демонстрация запроса доступа к календарю.</string>
<key>NSCalendarsFullAccessUsageDescription</key><string>Демонстрация запроса доступа к календарю.</string>
<key>NSRemindersFullAccessUsageDescription</key><string>Демонстрация запроса доступа к напоминаниям.</string>
</dict></plist>
EOF
  if tmo 240 xcrun swiftc -O -o "$app/Contents/MacOS/TCCDemo" "$tcc/main.swift"; then
    tmo 30 codesign -s - --force --deep "$app"
    for svc in contacts camera microphone calendar reminders; do
      tmo 10 tccutil reset All com.example.tccdemo
      tmo 20 open -n "$app" --args "$svc"
      shot "36-tcc-$svc" 10
      pkill -x TCCDemo 2>/dev/null || true; sleep 1
    done
  else
    say "swiftc не собрал демо-приложение"
  fi
else
  say "swiftc не найден — запросы TCC пропущены"
fi


rm -rf "$tcc" "$out"/*.command
echo "готово"
