#!/usr/bin/env bash
# collect-readonly.sh — набор команд ТОЛЬКО НА ЧТЕНИЕ для сверки глав книги с реальной macOS.
# Ничего не меняет, sudo не использует. Каждая команда защищена проверкой наличия.
# Запуск: bash labs/macos/collect-readonly.sh > mac-readonly-report.txt 2>&1
# Перед публикацией отчёта просмотрите его (серийный номер, имя пользователя, адреса).
set -uo pipefail

run() { # run ЗАГОЛОВОК команда...
  local title="$1"; shift
  printf '\n== %s ==\n$ %s\n' "$title" "$*"
  if command -v "$1" >/dev/null 2>&1; then "$@" 2>&1; printf '[exit %s]\n' "$?"; else echo "(команда $1 недоступна)"; fi
}

printf 'Отчёт: %s (UTC)\n' "$(date -u '+%Y-%m-%d %H:%M:%S')"
run "ОС" sw_vers
run "Ядро и архитектура" uname -srm
run "Оболочка" bash -c 'echo "SHELL=$SHELL"; zsh --version'
run "PID 1" ps -o pid,ppid,comm -p 1
run "Диск /" df -h /
run "Тома" diskutil list
run "Тома APFS" diskutil apfs list
run "SIP" csrutil status
run "FileVault" fdesetup status
run "Gatekeeper" spctl --status
run "Время работы" uptime
run "Сетевые порты (имена)" networksetup -listallhardwareports
run "Сетевые сервисы" networksetup -listallnetworkservices
run "DNS системы" scutil --dns
run "Маршрут по умолчанию" route -n get default
run "Версия sed (BSD или GNU?)" bash -c 'sed --version 2>&1 | head -1 || true'
run "Версия bash" bash --version
run "Профили" profiles list
run "Системные расширения" systemextensionsctl list
run "Время загрузки Time Machine (статус)" tmutil status
run "Железо (первые строки)" bash -c 'system_profiler SPHardwareDataType | head -20'
run "Версия plutil" bash -c 'plutil -help 2>&1 | head -3'
run "Версия git" git --version
run "Python" bash -c 'python3 --version'
printf '\n== Конец отчёта ==\n'
