#!/bin/bash
# capture-apps.sh — снимки окон обычных программ macOS (системные приложения и утилиты). Только открывает программы и делает снимки.
# ТОЛЬКО для одноразового раннера: часть программ может показать окно первого запуска или запрос разрешения (это тоже реальный интерфейс).
# Поддерживает CAPTURE_LANG=ru и CAPTURE_DARK=1, как capture-screens.sh. Отсутствующие программы пропускаются.
# Использование: bash labs/macos/capture-apps.sh [каталог]
set -u
out="${1:-apps}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"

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

# Имя программы|слаг файла|процесс для завершения (если отличается — после второй черты)
apps=(
  "Safari|safari" "Mail|mail" "Messages|messages" "Maps|maps" "Photos|photos" "FaceTime|facetime"
  "Calendar|calendar" "Contacts|contacts" "Reminders|reminders" "Notes|notes" "Music|music" "TV|tv"
  "App Store|app-store" "TextEdit|textedit" "Calculator|calculator" "Preview|preview" "Stickies|stickies"
  "Font Book|font-book" "Dictionary|dictionary" "Chess|chess" "Photo Booth|photo-booth" "Image Capture|image-capture"
  "Voice Memos|voice-memos" "Books|books" "Stocks|stocks" "Home|home" "Clock|clock" "Weather|weather"
  "Passwords|passwords" "Freeform|freeform" "Automator|automator" "Grapher|grapher" "ColorSync Utility|colorsync-utility"
  "Digital Color Meter|digital-color-meter" "Audio MIDI Setup|audio-midi-setup" "Bluetooth File Exchange|bluetooth-file-exchange"
  "Migration Assistant|migration-assistant" "Screenshot|screenshot" "VoiceOver Utility|voiceover-utility"
  "Directory Utility|directory-utility" "Ticket Viewer|ticket-viewer" "Screen Sharing|screen-sharing"
  "Archive Utility|archive-utility" "Wireless Diagnostics|wireless-diagnostics" "Feedback Assistant|feedback-assistant"
  "Shortcuts|shortcuts" "Script Editor|script-editor" "Keychain Access|keychain-access" "Console|console"
  "Activity Monitor|activity-monitor" "Disk Utility|disk-utility" "System Information|system-information"
)

n=40
for entry in "${apps[@]}"; do
  name="${entry%%|*}"
  slug="${entry#*|}"
  if open -a "$name" 2>/dev/null; then
    sleep 6
    screencapture -x "$out/$n-app-$slug.png" 2>/dev/null || echo "не удалось снять $name"
    pkill -x "$name" 2>/dev/null || true
    sleep 1
    n=$((n + 1))
  else
    echo "пропущено (нет программы): $name"
  fi
done
ls "$out" | wc -l
