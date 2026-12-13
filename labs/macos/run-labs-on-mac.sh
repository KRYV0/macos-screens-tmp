#!/bin/bash
# run-labs-on-mac.sh — прогон лабораторных и вспомогательных скриптов книги на настоящей macOS системными (BSD) утилитами.
# Распаковывает payload.b64 (tar.gz с labs/, scripts/, configs/), запускает автотест лабораторий (системная bash 3.2) и скрипт диагностики.
# Результат — как есть, включая падения: цель — выяснить, какие лабораторные переносимы на macOS.
# Только для одноразового раннера (создаёт и удаляет файлы в ~/macos-lab-test внутри временного LAB_ROOT).
set -u
out="${1:-labs-out}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
work="$(mktemp -d)"
base64 -D < payload.b64 > "$work/p.tgz" 2>/dev/null || base64 -d < payload.b64 > "$work/p.tgz"
tar -xzf "$work/p.tgz" -C "$work"
cd "$work" || exit 1
export PATH=/usr/bin:/bin:/usr/sbin:/sbin   # как у «голого» Mac: BSD-утилиты, bash 3.2
{
  echo "== PATH=$PATH"; echo "== bash: $(/bin/bash --version | head -1)"
  echo; echo "== test-labs.sh"
  /bin/bash scripts/verification/test-labs.sh 2>&1 | head -150
  echo; echo "== collect-diagnostics.sh (ветка macOS)"
  /bin/bash scripts/bash/collect-diagnostics.sh 2>&1 | head -80
  echo; echo "== check_plist.py"
  python3 -I scripts/python/check_plist.py configs/com.example.hello.plist configs/example-wifi.mobileconfig 2>&1
  echo; echo "== plutil -lint (настоящая проверка)"
  plutil -lint configs/com.example.hello.plist configs/example-wifi.mobileconfig 2>&1
} > "$out/labs-on-mac.txt" 2>&1
rm -rf "$work"
tail -5 "$out/labs-on-mac.txt"
