#!/bin/bash
# verify-book-commands.sh РЕЖИМ [КАТАЛОГ] — выполняет на macOS команды, описанные в книге, и сохраняет фактический вывод.
#   РЕЖИМ safe  — только чтение и работа во временном каталоге.
#   РЕЖИМ risky — изменяющие команды (пользователи, launchd, DNS, PF, Gatekeeper, образы дисков, пакеты, Rosetta...).
# ТОЛЬКО ДЛЯ ОДНОРАЗОВОЙ ВИРТУАЛЬНОЙ МАШИНЫ (раннер GitHub Actions): режим risky меняет настройки системы. НЕ запускайте risky на своём Mac.
# Внешние системы не сканируются и не атакуются; сетевые обращения — только к example.com и службам Apple (softwareupdate, brew).
# Совместимо с bash 3.2 (системная bash macOS). Каждый тест ограничен по времени (perl alarm).
set -u
mode="${1:-safe}"
out="${2:-verify-out}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
log="$out/verify-$mode.txt"
: > "$log"

T="$(mktemp -d)"
me="$(id -un)"
uid="$(id -u)"
S="sudo -n"
export T me uid S out

# t ID ОПИСАНИЕ КОМАНДА [ТАЙМАУТ_СЕК]
t() {
  local id="$1" title="$2" cmd="$3" secs="${4:-60}"
  {
    printf '\n### %s — %s\n$ %s\n' "$id" "$title" "$cmd"
    perl -e 'alarm shift @ARGV; exec @ARGV' "$secs" /bin/bash -c "$cmd" 2>&1 | head -c 3500
    printf '\n[exit %s]\n' "${PIPESTATUS[0]}"
  } >> "$log"
}

printf 'verify-book-commands.sh режим=%s, %s UTC\n' "$mode" "$(date -u '+%Y-%m-%d %H:%M:%S')" >> "$log"
t S00 "версия ОС" 'sw_vers; uname -srm; arch; sysctl -n hw.model; sysctl hw.memsize hw.ncpu'

if [ "$mode" = "safe" ]; then
  # --- оболочки и BSD против GNU (главы 5.1–5.3) ---
  t S02 "bash/zsh: слова и шаблоны" 'bash -c '"'"'n="Mac Book"; printf "[%s]\n" $n; ls *.nomatch 2>&1 | head -1'"'"'; zsh -c '"'"'n="Mac Book"; printf "[%s]\n" $n; ls *.nomatch'"'"' 2>&1 | head -3'
  t S02b "type и PATH" 'type cd ls; type -a echo; echo "$PATH"'
  t S03 "GNU-опции в BSD-утилитах" 'ls --help 2>&1 | head -2; sed --version 2>&1 | head -1; stat -c "%a" /etc 2>&1 | head -1; date -d yesterday 2>&1 | head -1; readlink -f /tmp 2>&1 | head -1; du --max-depth=1 /etc 2>&1 | head -1; ps --forest 2>&1 | head -1; grep -P a /dev/null 2>&1 | head -1'
  t S03b "BSD-эквиваленты" 'stat -f "%Lp %Sp" /etc; date -v-1d +%F; du -d 1 /etc 2>/dev/null | tail -1; sed -i "" "s/a/b/" /dev/null 2>&1 | head -1; printf "a\n" > "$T/f"; sed -i "" "s/a/b/" "$T/f"; cat "$T/f"; printf "a\n" > "$T/g"; sed -i "s/a/b/" "$T/g" 2>&1 | head -1'
  t S03c "коды возврата ls" '/bin/ls /nonexistent; echo "ls rc=$?"; true; echo "true=$?"; false; echo "false=$?"'
  t S03d "mktemp" 'mktemp; mktemp -t lab; mktemp -d "${TMPDIR:-/tmp}/lab.XXXXXX"'
  t S03e "сигналы и их номера" 'kill -l | tr "\n" " " | head -c 400; echo; sleep 30 & p=$!; kill -STOP $p; ps -o pid,stat,comm -p $p | tail -1; kill -CONT $p; ps -o stat= -p $p; kill -TERM $p; wait $p; echo "wait rc=$?"'
  t S03f "ps BSD-синтаксис" 'ps -ax -o pid,ppid,comm | head -4; ps aux | head -2'
  # --- файловая система (4.1, 18.2) ---
  t S04 "df и тома" 'df -h /; df -h /System/Volumes/Data; mount | head -8'
  t S04b "diskutil info /" 'diskutil info / | grep -E "Volume Name|File System|Mount Point|Sealed|Snapshot|Device Node|Role"'
  t S04c "firmlinks" 'cat /usr/share/firmlinks | head -8; ls -ld /etc /var /tmp; readlink /etc /var /tmp; ls /System/Volumes'
  t S04d "флаг restricted" 'ls -lO /System | head -5; ls -lOd /usr /usr/bin /usr/local /bin | head -5'
  t S04e "Time Machine (чтение)" 'tmutil destinationinfo; tmutil listlocalsnapshots /; tmutil status | head -6'
  # --- пользователи и права (6.1–6.3) ---
  t S05 "id, dscl, группы" 'id; dscl . -list /Users | head -12; dscl . -read /Users/$me UniqueID UserShell NFSHomeDirectory; dscl . -read /Groups/admin GroupMembership; dseditgroup -o checkmember -m $me admin; dscacheutil -q user | head -10'
  t S05b "/etc/passwd на macOS" 'cut -d: -f1 /etc/passwd | head -6; grep -c "^$me:" /etc/passwd; $S true && echo sudo-n-ok; umask'
  t S05c "TCC.db защищена" 'ls -lOd "$HOME/Library/Application Support/com.apple.TCC" 2>&1; sqlite3 "$HOME/Library/Application Support/com.apple.TCC/TCC.db" ".tables" 2>&1 | head -3; tccutil help 2>&1 | head -3'
  # --- процессы, launchd, ресурсы (7.x, 15.1) ---
  t S06 "launchd PID 1 и списки" 'ps -o pid,ppid,comm -p 1; launchctl list | head -6; ls /Library/LaunchDaemons /Library/LaunchAgents "$HOME/Library/LaunchAgents" 2>&1 | head -8; ls /System/Library/LaunchDaemons | head -3'
  t S06b "launchctl print домена" 'launchctl print gui/$uid | head -12'
  t S06c "метрики" 'top -l 1 -n 4 | head -12; vm_stat | head -6; memory_pressure | head -8; iostat -c 2 | head -4; pmset -g | head -8; uptime'
  t S06d "lsof и порты" 'lsof -iTCP -sTCP:LISTEN -n -P | head -5; netstat -an | head -4'
  # --- сеть (8.1–8.4) ---
  t S07 "networksetup" 'networksetup -listallnetworkservices; networksetup -getinfo Ethernet; networksetup -getdnsservers Ethernet; networksetup -listnetworkserviceorder | head -6'
  t S07b "scutil" 'scutil --nwi | head -10; scutil --proxy | head -6; scutil --get ComputerName; scutil --get LocalHostName'
  t S07c "адреса и маршруты" 'ipconfig getifaddr en0; ifconfig en0 | head -6; route -n get default | head -5; netstat -rn | head -6; arp -a | head -3'
  t S07d "DNS и TLS" 'dig +short example.com | head -2; dscacheutil -q host -a name example.com | head -4; curl -sI https://example.com | head -2; nc -zv example.com 443 2>&1 | tail -1; openssl s_client -connect example.com:443 -servername example.com </dev/null 2>/dev/null | head -4'
  t S07e "брандмауэры (чтение)" '/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate; $S pfctl -s info 2>&1 | head -4'
  # --- безопасность (9.x) ---
  t S08 "SIP, FileVault, Gatekeeper" 'csrutil status; csrutil authenticated-root status; fdesetup status; spctl --status'
  t S08b "codesign системного приложения" 'codesign -dv --verbose=2 /System/Applications/Calculator.app 2>&1 | head -8; codesign --verify --deep --strict --verbose=2 /System/Applications/Calculator.app 2>&1 | head -3; spctl --assess --type execute --verbose /System/Applications/Calculator.app 2>&1 | head -2'
  t S08c "расширения и профили" 'systemextensionsctl list; profiles list; profiles status -type enrollment 2>&1 | head -4; kmutil showloaded --list-only 2>&1 | head -4'
  t S08d "Keychain (чтение)" 'security list-keychains; security default-keychain 2>&1 | head -2'
  # --- пакеты и разработка (10.1, 11.x) ---
  t S09 "pkgutil и Homebrew" 'pkgutil --pkgs | head -5; brew --version | head -1; brew --prefix; ls /opt/homebrew /usr/local 2>&1 | head -4'
  t S09b "инструменты разработки" 'xcode-select -p; xcodebuild -version 2>&1 | head -2; swift --version 2>&1 | head -2; clang --version | head -1; git --version; python3 --version'
  t S09c "форматы файлов" 'file /bin/ls /usr/bin/python3; lipo -archs /bin/ls; otool -hv /bin/ls | head -3; otool -L /bin/ls | head -3'
  # --- автоматизация (12.1) ---
  t S10 "osascript, plutil, defaults" 'osascript -e "return (system version of (system info))"; osascript -l JavaScript -e "1+1"; plutil -p /System/Library/CoreServices/SystemVersion.plist | head -6; plutil -convert json -o - /System/Library/CoreServices/SystemVersion.plist; plutil -lint /System/Library/CoreServices/SystemVersion.plist; defaults read NSGlobalDomain AppleInterfaceStyle 2>&1 | head -1; defaults read com.apple.finder AppleShowAllFiles 2>&1 | head -1'
  t S10b "system_profiler -json, shortcuts, pasteboard" 'system_profiler SPHardwareDataType -json | head -8; shortcuts list 2>&1 | head -3; echo hello | pbcopy; pbpaste; mdfind -name Calculator | head -2'
  # --- журналы и диагностика (7.3, 15.1) ---
  t S11 "Unified Logging" 'log show --last 1m --style compact 2>&1 | head -4; log show --last 5m --predicate "process == \"launchd\"" --style compact 2>&1 | head -4; log show --last 3m --predicate "eventMessage CONTAINS[c] \"error\"" --info --style compact 2>&1 | head -4' 90
  t S11b "sample, powermetrics" 'sample Finder 1 -mayDie 2>&1 | head -12; $S powermetrics -n 1 -i 500 --samplers cpu_power 2>&1 | head -12; sysdiagnose -h 2>&1 | head -6' 90
  t S11c "обновления ОС" 'softwareupdate -l 2>&1 | head -10' 120
  # --- виртуализация и архитектуры (1.3, 14.1) ---
  t S12 "виртуализация" 'sysctl kern.hv_support kern.hv_vmm_present 2>&1; ls /System/Library/Frameworks | grep -E "^(Virtualization|Hypervisor)"; sysctl -n kern.version; ioreg -l | head -3'
  t S12b "Rosetta без установки" 'arch -x86_64 uname -m 2>&1 | head -2; ls -d /Library/Apple/usr/share/rosetta 2>&1 | head -1'
fi

if [ "$mode" = "risky" ]; then
  # R01 launchd (7.2)
  t R01 "агент launchd: жизненный цикл" 'mkdir -p "$HOME/Library/LaunchAgents"; p="$HOME/Library/LaunchAgents/com.example.hello.plist"; printf "%s\n" "<?xml version=\"1.0\" encoding=\"UTF-8\"?><!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\"><plist version=\"1.0\"><dict><key>Label</key><string>com.example.hello</string><key>ProgramArguments</key><array><string>/bin/echo</string><string>hello from launchd</string></array><key>StandardOutPath</key><string>/tmp/com.example.hello.out</string><key>RunAtLoad</key><true/></dict></plist>" > "$p"; plutil -lint "$p"; launchctl bootstrap gui/$uid "$p"; echo "bootstrap rc=$?"; sleep 3; cat /tmp/com.example.hello.out; launchctl print gui/$uid/com.example.hello | head -14; launchctl kickstart -k gui/$uid/com.example.hello; launchctl bootout gui/$uid/com.example.hello; echo "bootout rc=$?"; launchctl list | grep -c example; rm -f "$p" /tmp/com.example.hello.out'
  t R01b "агент launchd: испорченный plist и legacy load" 'p="$T/bad.plist"; printf "not a plist" > "$p"; plutil -lint "$p"; launchctl bootstrap gui/$uid "$p" 2>&1 | head -3; q="$HOME/Library/LaunchAgents/com.example.legacy.plist"; mkdir -p "$HOME/Library/LaunchAgents"; printf "%s\n" "<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict><key>Label</key><string>com.example.legacy</string><key>ProgramArguments</key><array><string>/usr/bin/true</string></array></dict></plist>" > "$q"; launchctl load "$q" 2>&1 | head -2; launchctl list | grep -c legacy; launchctl unload "$q" 2>&1 | head -2; rm -f "$q"'
  t R01c "демон launchd: владелец и права файла" 'd=/Library/LaunchDaemons/com.example.daemon.plist; printf "%s\n" "<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict><key>Label</key><string>com.example.daemon</string><key>ProgramArguments</key><array><string>/usr/bin/true</string></array></dict></plist>" > "$T/d.plist"; $S cp "$T/d.plist" $d; $S chmod 666 $d; $S launchctl bootstrap system $d 2>&1 | head -3; $S chown root:wheel $d; $S chmod 644 $d; $S launchctl bootstrap system $d 2>&1 | head -3; $S launchctl print system/com.example.daemon 2>&1 | head -4; $S launchctl bootout system/com.example.daemon 2>&1 | head -2; $S rm -f $d'
  # R02 defaults (12.1, 5.4)
  t R02 "defaults write/read/delete и plist" 'defaults write com.example.test key -string value; defaults read com.example.test key; defaults read-type com.example.test key; plutil -p "$HOME/Library/Preferences/com.example.test.plist"; defaults export com.example.test - | head -6; defaults delete com.example.test; defaults read com.example.test 2>&1 | head -1'
  # R03 пользователи (6.3)
  t R03 "создание и удаление пользователя" '$S sysadminctl -addUser labtest -fullName "Lab Test" -password "LabOnly-1!" 2>&1 | head -3; dscl . -read /Users/labtest UniqueID NFSHomeDirectory UserShell; dseditgroup -o checkmember -m labtest admin; $S dseditgroup -o edit -a labtest -t user admin; dseditgroup -o checkmember -m labtest admin; $S dseditgroup -o edit -d labtest -t user admin; dseditgroup -o checkmember -m labtest admin; $S sysadminctl -deleteUser labtest 2>&1 | head -2; dscl . -list /Users | grep -c labtest'
  # R04 права, ACL, флаги (6.1)
  t R04 "права: root против обычного пользователя" 'echo secret > "$T/p"; chmod 600 "$T/p"; $S cp "$T/p" "$T/rootonly"; $S chown root:wheel "$T/rootonly"; $S chmod 600 "$T/rootonly"; cat "$T/rootonly" 2>&1 | head -1; $S cat "$T/rootonly"; mkdir "$T/d0"; chmod 000 "$T/d0"; ls "$T/d0" 2>&1 | head -1; $S ls "$T/d0" | head -1; chmod 755 "$T/d0"'
  t R04b "ACL и флаги файла" 'f="$T/acl"; echo x > "$f"; chmod +a "user:nobody allow read" "$f"; ls -le "$f"; chflags uchg "$f"; rm -f "$f" 2>&1 | head -1; ls -lO "$f"; chflags nouchg "$f"; rm -f "$f"; echo removed=$?'
  t R04c "SIP и системные каталоги" '$S touch /System/lab-test 2>&1 | head -1; $S touch /usr/bin/lab-test 2>&1 | head -1; $S touch /usr/local/lab-test 2>&1 | head -1; $S rm -f /usr/local/lab-test; $S csrutil disable 2>&1 | head -3'
  # R05 Gatekeeper и подпись (9.2)
  t R05 "подпись ad-hoc, изменение, карантин, spctl" 'app="$T/DemoApp.app"; mkdir -p "$app/Contents/MacOS"; printf "#!/bin/bash\nexit 0\n" > "$app/Contents/MacOS/DemoApp"; chmod +x "$app/Contents/MacOS/DemoApp"; printf "%s\n" "<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict><key>CFBundleExecutable</key><string>DemoApp</string><key>CFBundleIdentifier</key><string>com.example.demoapp</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>" > "$app/Contents/Info.plist"; codesign -dv "$app" 2>&1 | head -2; codesign -s - --force --deep "$app" 2>&1 | head -2; codesign -dv --verbose=2 "$app" 2>&1 | head -6; codesign --verify --strict --verbose=2 "$app" 2>&1 | head -2; spctl --assess --type execute --verbose "$app" 2>&1 | head -2; echo "# tamper" >> "$app/Contents/MacOS/DemoApp"; codesign --verify --strict --verbose=2 "$app" 2>&1 | head -3; xattr -w com.apple.quarantine "0083;$(printf "%x" $(date +%s));Safari;" "$app"; xattr -l "$app"; xattr -d com.apple.quarantine "$app"; xattr -l "$app" | wc -l'
  t R05b "Gatekeeper выключить и включить" '$S spctl --master-disable 2>&1 | head -2; spctl --status; $S spctl --master-enable 2>&1 | head -2; spctl --status'
  # R06 диски, снимки, клоны (4.1, 4.2, 18.2)
  t R06 "образ APFS, клон и снимок" 'cd "$T"; hdiutil create -quiet -size 200m -fs APFS -volname LabVol lab.dmg; hdiutil attach -quiet lab.dmg; diskutil info /Volumes/LabVol | grep -E "File System|Mount Point|Volume Name"; dd if=/dev/urandom of=/Volumes/LabVol/big bs=1m count=40 2>/dev/null; df -k /Volumes/LabVol | tail -1; cp -c /Volumes/LabVol/big /Volumes/LabVol/clone; echo "--- после клона cp -c"; df -k /Volumes/LabVol | tail -1; cp /Volumes/LabVol/big /Volumes/LabVol/copy; echo "--- после обычной копии"; df -k /Volumes/LabVol | tail -1; ls -l /Volumes/LabVol | head -6' 120
  t R06b "снимок тома и место" 'diskutil apfs snapshot LabVol -name snap1 2>&1 | head -2; diskutil apfs listSnapshots LabVol 2>&1 | head -8; df -k /Volumes/LabVol | tail -1; rm /Volumes/LabVol/big /Volumes/LabVol/copy; echo "--- после удаления файлов при живом снимке"; df -k /Volumes/LabVol | tail -1; diskutil apfs deleteSnapshot LabVol -name snap1 2>&1 | head -2; echo "--- после удаления снимка"; df -k /Volumes/LabVol | tail -1' 120
  t R06c "стереть и отмонтировать образ" 'diskutil eraseVolume APFS NewName /Volumes/LabVol 2>&1 | head -3; diskutil list | grep -E "NewName|LabVol"; hdiutil detach -quiet /Volumes/NewName 2>&1 | head -1; hdiutil detach -quiet /Volumes/LabVol 2>&1 | head -1; ls /Volumes' 120
  t R06d "локальный снимок Time Machine" '$S tmutil localsnapshot 2>&1 | head -3; tmutil listlocalsnapshots / 2>&1 | head -3; d=$(tmutil listlocalsnapshotdates / 2>/dev/null | tail -1); echo "date=$d"; [ -n "$d" ] && $S tmutil deletelocalsnapshots "$d" 2>&1 | head -2; tmutil listlocalsnapshots / 2>&1 | head -3' 120
  # R07 пакеты и DMG (10.1)
  t R07 "pkg: сборка, проверка подписи, установка, удаление записи" 'cd "$T"; pkgbuild --nopayload --identifier com.example.demo --version 1.0 demo.pkg 2>&1 | tail -1; pkgutil --check-signature demo.pkg 2>&1 | head -3; $S installer -pkg demo.pkg -target / 2>&1 | tail -2; pkgutil --pkgs | grep com.example.demo; pkgutil --pkg-info com.example.demo | head -4; $S pkgutil --forget com.example.demo 2>&1 | head -1; pkgutil --pkgs | grep -c com.example.demo'
  t R07b "dmg: образ, монтирование, список, отмонтирование" 'cd "$T"; mkdir src; echo demo > src/readme.txt; hdiutil create -quiet -volname DemoVolume -srcfolder src demo.dmg; hdiutil attach -quiet demo.dmg; ls -l /Volumes/DemoVolume; hdiutil info | grep -E "image-path|/Volumes/DemoVolume" | head -3; hdiutil detach -quiet /Volumes/DemoVolume; ls /Volumes'
  # R08 сеть (8.3, 8.4, 17.1)
  t R08 "DNS: подмена сервера и восстановление" 'networksetup -getdnsservers Ethernet; $S networksetup -setdnsservers Ethernet 192.0.2.53; networksetup -getdnsservers Ethernet; scutil --dns | head -6; dig +time=2 +tries=1 example.com 2>&1 | grep -E "status|timed out|no servers" | head -2; dscacheutil -q host -a name example.com 2>&1 | head -2; $S networksetup -setdnsservers Ethernet Empty; networksetup -getdnsservers Ethernet; $S dscacheutil -flushcache; $S killall -HUP mDNSResponder; sleep 2; dig +short +time=3 example.com | head -1; scutil --dns | head -4' 120
  t R08b "имя хоста и восстановление" 'old=$(scutil --get LocalHostName); echo "old=$old"; $S scutil --set LocalHostName labhost1; scutil --get LocalHostName; $S scutil --set LocalHostName "$old"; scutil --get LocalHostName'
  t R08c "PF: синтаксис, включение, правила, выключение" 'printf "pass all\n" > "$T/pf-ok.conf"; printf "block banana\n" > "$T/pf-bad.conf"; $S pfctl -n -f "$T/pf-ok.conf" 2>&1 | head -2; echo "ok-rc=$?"; $S pfctl -n -f "$T/pf-bad.conf" 2>&1 | head -3; $S pfctl -e 2>&1 | head -2; $S pfctl -f "$T/pf-ok.conf" 2>&1 | head -2; $S pfctl -s rules 2>&1 | head -3; $S pfctl -s info 2>&1 | head -3; $S pfctl -d 2>&1 | head -2; curl -sI --max-time 10 https://example.com | head -1'
  t R08d "Application Firewall" 'f=/usr/libexec/ApplicationFirewall/socketfilterfw; $f --getglobalstate; $S $f --setglobalstate on 2>&1 | head -2; $f --getglobalstate; $S $f --setglobalstate off 2>&1 | head -2; $f --getglobalstate'
  t R08e "tcpdump и lsof на loopback" '$S tcpdump -i lo0 -c 3 -nn icmp 2>&1 & sleep 2; ping -c 3 127.0.0.1 | tail -2; wait; nc -l 127.0.0.1 45679 & sleep 1; lsof -iTCP:45679 -sTCP:LISTEN -n -P | head -3; kill %2 2>/dev/null; true' 40
  t R08f "SSH: права ключа и Remote Login" 'ssh-keygen -q -t ed25519 -N "" -f "$T/k"; ls -l "$T/k" "$T/k.pub" | cut -c1-12,40-; chmod 644 "$T/k"; ssh -i "$T/k" -o BatchMode=yes -o ConnectTimeout=3 -o StrictHostKeyChecking=no localhost true 2>&1 | head -4; chmod 600 "$T/k"; $S systemsetup -getremotelogin 2>&1 | head -2; ssh-keygen -lf "$T/k.pub"'
  # R09 TCC (6.2)
  t R09 "TCC: сброс разрешений и доступ к папкам" '$S tccutil reset All com.example.none 2>&1 | head -2; tccutil reset Camera 2>&1 | head -2; ls ~/Documents ~/Desktop ~/Downloads 2>&1 | head -4; echo "rc=$?"'
  # R10 Homebrew и GNU-утилиты (5.2, 10.1)
  t R10 "Homebrew: установка GNU coreutils, sed и удаление" 'brew --prefix; brew install coreutils gnu-sed 2>&1 | tail -2; gsed --version | head -1; gls --version | head -1; echo "a" > "$T/h"; gsed -i "s/a/b/" "$T/h"; cat "$T/h"; brew uninstall gnu-sed coreutils 2>&1 | tail -1' 400
  # R11 Rosetta (1.3)
  t R11 "Rosetta 2" '$S softwareupdate --install-rosetta --agree-to-license 2>&1 | tail -3; arch -x86_64 uname -m 2>&1 | head -2; arch -x86_64 /bin/bash -c "uname -m; arch" 2>&1 | head -3; file /bin/ls | head -2; lipo -archs /bin/ls' 300
  # R12 sysdiagnose (15.1)
  t R12 "sysdiagnose: запуск и размер архива" 'mkdir -p "$T/sd"; $S sysdiagnose -u -f "$T/sd" -n 2>&1 | tail -4; ls -l "$T/sd" | cut -c1-12,25-100 | head -4; du -sh "$T/sd"; $S rm -rf "$T/sd"' 600
  # R13 отладка и ядро (18.x)
  t R13 "dtrace, kmutil, ioreg, sysctl" '$S dtrace -l 2>&1 | head -3; $S dtrace -l 2>/dev/null | wc -l; kmutil showloaded --list-only 2>&1 | wc -l; ioreg -l | wc -l; sysctl kern.version; sysctl -a 2>/dev/null | wc -l' 90
  # R14 принудительное завершение своих процессов (7.1)
  t R14 "kill -9 своего процесса и коды" 'sleep 100 & p=$!; kill -9 $p; wait $p; echo "after kill -9: $?"; sleep 100 & p=$!; kill -INT $p; wait $p; echo "after INT: $?"; sleep 100 & p=$!; kill -HUP $p; wait $p; echo "after HUP: $?"'
fi

printf '\nКонец (%s)\n' "$mode" >> "$log"
rm -rf "$T" 2>/dev/null || true
ls -l "$log"
