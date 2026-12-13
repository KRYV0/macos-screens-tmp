#!/usr/bin/env bash
# capture-extra.sh — дополнительные снимки для одноразового раннера GitHub Actions (виртуальная машина Apple).
# Цель: то, что не вышло в capture-screens.sh — запрос TCC, тёмная тема, Setup Assistant, Touch ID, FileVault,
# запрос Automation, диалоги osascript, больше панелей настроек, Terminal с man/top/sudo.
# ТОЛЬКО для одноразового раннера: меняет настройки (тема, сброс TCC для своего демо-приложения).
# Совместимо с bash 3.2. Каждая команда ограничена по времени. Использование: bash capture-extra.sh [каталог] ; DARK=1 — тёмная тема.
set -uo pipefail
out="${1:-extra}"; mkdir -p "$out"; out="$(cd "$out" && pwd)"
log="$out/extra-log.txt"; : > "$log"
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

# Запросы TCC/Automation вынесены в capture-tcc.sh (висящий запрос портит последующие снимки).
# --- Диалоги osascript (глава 12.1) ---
(tmo 25 osascript -e 'display dialog "Резервная копия завершена" with title "Backup" buttons {"OK"} default button "OK" with icon note giving up after 20') &
shot 30-osascript-dialog 4
pkill -x osascript 2>/dev/null || true
(tmo 25 osascript -e 'display alert "Нужно подтверждение" message "Удалить временные файлы?" as critical buttons {"Отмена","Удалить"} giving up after 20') &
shot 31-osascript-alert 4
pkill -x osascript 2>/dev/null || true
tmo 10 osascript -e 'display notification "Скрипт завершён" with title "Automation" subtitle "osascript"'
shot 32-osascript-notification 3

# --- Terminal с разными командами ---
cat > "$out/t1.command" <<'EOF'
#!/bin/bash
clear
echo '$ man ls | head -20'; man ls | col -b | head -20
echo; echo '$ ls -le /etc/hosts; ls -lO /usr/bin/ssh'; ls -le /etc/hosts; ls -lO /usr/bin/ssh
echo; echo '$ top -l 1 -n 5 | head -12'; top -l 1 -n 5 | head -12
sleep 600
EOF
chmod +x "$out/t1.command"
tmo 20 open -a Terminal "$out/t1.command"; shot 33-terminal-man-top 9; quit_app Terminal
cat > "$out/t2.command" <<'EOF'
#!/bin/bash
clear
echo '$ sudo -k; sudo -v'
sudo -k
sudo -v < /dev/null
echo "код возврата: $?"
echo; echo '$ defaults read com.apple.dock | head -8'; defaults read com.apple.dock | head -8
echo; echo '$ system_profiler SPSoftwareDataType | head -12'; system_profiler SPSoftwareDataType | head -12
sleep 600
EOF
chmod +x "$out/t2.command"
tmo 20 open -a Terminal "$out/t2.command"; shot 34-terminal-sudo-defaults 12; quit_app Terminal

# --- Больше панелей настроек ---
for pane in \
  "40-pane-wifi|x-apple.systempreferences:com.apple.wifi-settings-extension" \
  "41-pane-bluetooth|x-apple.systempreferences:com.apple.BluetoothSettings" \
  "42-pane-displays|x-apple.systempreferences:com.apple.Displays-Settings.extension" \
  "43-pane-lock-screen|x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension" \
  "44-pane-touch-id|x-apple.systempreferences:com.apple.Touch-ID-Settings.extension" \
  "45-pane-notifications|x-apple.systempreferences:com.apple.Notifications-Settings.extension" \
  "46-pane-keyboard|x-apple.systempreferences:com.apple.Keyboard-Settings.extension" \
  "47-pane-accessibility|x-apple.systempreferences:com.apple.Accessibility-Settings.extension" \
  "48-pane-screen-time|x-apple.systempreferences:com.apple.Screen-Time-Settings.extension" \
  "49-pane-printers|x-apple.systempreferences:com.apple.Print-Scan-Settings.extension" \
  "50-pane-date-time|x-apple.systempreferences:com.apple.Date-Time-Settings.extension" \
  "51-pane-language-region|x-apple.systempreferences:com.apple.Localization-Settings.extension" \
  "52-pane-startup-disk|x-apple.systempreferences:com.apple.Startup-Disk-Settings.extension" \
  "53-pane-transfer-reset|x-apple.systempreferences:com.apple.Transfer-Reset-Settings.extension" \
  "54-pane-passwords|x-apple.systempreferences:com.apple.Passwords-Settings.extension" \
  "55-pane-internet-accounts|x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension" \
  "56-pane-battery|x-apple.systempreferences:com.apple.Battery-Settings.extension" \
  "57-pane-desktop-dock|x-apple.systempreferences:com.apple.Desktop-Settings.extension" \
  "58-pane-sound|x-apple.systempreferences:com.apple.Sound-Settings.extension" \
  "59-pane-filevault|x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_FDE" \
  "60-pane-full-disk-access|x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles" \
  "61-pane-camera|x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Camera" \
  "62-pane-automation|x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Automation" \
  "63-pane-accessibility-privacy|x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility"; do
  name="${pane%%|*}"; url="${pane#*|}"
  tmo 20 open "$url"
  shot "$name" 6
done
quit_app "System Settings"

# --- Setup Assistant, Connect to Server, Get Info, Package Contents, Spotlight-подобное ---
tmo 20 open "/System/Library/CoreServices/Setup Assistant.app"; shot 70-setup-assistant 10; quit_app "Setup Assistant"
tmo 20 open "smb://192.0.2.1/share"
shot 71-connect-to-server-attempt 4
pkill -x NetAuthSysAgent 2>/dev/null || true
tmo 20 osascript -e 'tell application "Finder" to open information window of (POSIX file "/Applications/Safari.app" as alias)'
shot 72-get-info-safari 6
tmo 20 open /Applications/Safari.app/Contents; shot 73-package-contents 5
tmo 20 open /System/Library/CoreServices; shot 74-coreservices 5
tmo 20 open -a "System Information"; shot 75-sysinfo-default 8
tmo 20 open -a "Disk Utility"; shot 76-disk-utility 6; quit_app "Disk Utility"; quit_app "System Information"
tmo 20 open -a "Activity Monitor"; shot 77-activity-monitor 6; quit_app "Activity Monitor"
tmo 20 open -a "Console"; shot 78-console 8; quit_app "Console"
tmo 20 open -a "Terminal"; shot 79-terminal-empty 6; quit_app Terminal

say "тема: AppleInterfaceStyle=$(defaults read -g AppleInterfaceStyle 2>&1)"
rm -rf "$out"/*.command
ls -l "$out" >> "$log"
if [ "${DARK:-}" = "1" ]; then defaults delete -g AppleInterfaceStyle 2>/dev/null || true; fi
echo "готово"
