#!/bin/bash
# verify-admin-support.sh РЕЖИМ [КАТАЛОГ] — инструменты администратора и службы поддержки на настоящей macOS (дополняет verify-book-commands.sh).
#   РЕЖИМ safe  — чтение и диагностика.
#   РЕЖИМ risky — изменяющие административные операции с возвратом исходного состояния (systemsetup, pmset, CUPS, Keychain, /etc/hosts, launchctl, профили).
# ТОЛЬКО ДЛЯ ОДНОРАЗОВОЙ ВИРТУАЛЬНОЙ МАШИНЫ (раннер GitHub Actions). НЕ запускайте risky на своём Mac.
# Совместимо с bash 3.2. Внешние системы не сканируются; сеть — только example.com / time.apple.com / службы Apple.
set -u
mode="${1:-safe}"
out="${2:-admin-out}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
log="$out/admin-$mode.txt"
: > "$log"
T="$(mktemp -d)"
me="$(id -un)"
uid="$(id -u)"
S="sudo -n"
export T me uid S out

t() { # t ID ОПИСАНИЕ КОМАНДА [ТАЙМАУТ_СЕК]
  local id="$1" title="$2" cmd="$3" secs="${4:-60}"
  {
    printf '\n### %s — %s\n$ %s\n' "$id" "$title" "$cmd"
    perl -e 'alarm shift @ARGV; exec @ARGV' "$secs" /bin/bash -c "$cmd" 2>&1 | head -c 3500
    printf '\n[exit %s]\n' "${PIPESTATUS[0]}"
  } >> "$log"
}
shot() { sleep "${2:-6}"; mkdir -p "$out/shots"; screencapture -x "$out/shots/$1.png" 2>/dev/null || true; }

printf 'verify-admin-support.sh режим=%s, %s UTC\n' "$mode" "$(date -u '+%Y-%m-%d %H:%M:%S')" >> "$log"
t A00 "версия" 'sw_vers; uname -srm'

if [ "$mode" = "safe" ]; then
  t A01 "кто и откуда" 'hostname; scutil --get HostName 2>&1 | head -1; who; w | head -3; last | head -4; groups; id -Gn'
  t A02 "sudo и sudoers" '$S -l 2>&1 | head -6; $S visudo -c 2>&1 | head -3; ls -l /etc/sudoers /etc/sudoers.d; sudo -V | head -1'
  t A03 "время и часовой пояс" 'date; $S systemsetup -gettimezone 2>&1 | head -1; $S systemsetup -getnetworktimeserver 2>&1 | head -1; $S systemsetup -getusingnetworktime 2>&1 | head -1; sntp time.apple.com 2>&1 | head -3' 40
  t A04 "питание и энергия" 'pmset -g | head -12; pmset -g assertions | head -8; pmset -g batt; system_profiler SPPowerDataType | head -12; caffeinate -t 1; echo "caffeinate rc=$?"; pmset -g log 2>&1 | head -4'
  t A05 "профили оборудования system_profiler" 'for x in SPSoftwareDataType SPStorageDataType SPNetworkDataType SPDisplaysDataType SPUSBDataType SPThunderboltDataType SPBluetoothDataType SPAirPortDataType SPPrintersDataType SPMemoryDataType SPAudioDataType SPCameraDataType SPNVMeDataType; do echo "== $x"; system_profiler $x 2>&1 | head -7; done' 180
  t A06 "печать (CUPS)" 'lpstat -p -d 2>&1 | head -4; lpstat -v 2>&1 | head -3; cupsctl 2>&1 | head -4; lpinfo -v 2>&1 | head -4; ls /etc/cups 2>&1 | head -4'
  t A07 "сетевые утилиты поддержки" 'ping -c 2 127.0.0.1 | tail -2; ping -c 2 -t 4 example.com | tail -2; traceroute -m 4 -w 1 example.com 2>&1 | head -6; nettop -l 1 -J bytes_in 2>&1 | head -4; networksetup -listpreferredwirelessnetworks en0 2>&1 | head -3; $S wdutil info 2>&1 | head -10; networkQuality -c -M 8 2>&1 | head -10' 90
  t A08 "MDM: profiles, mdmclient, управляемые настройки" 'profiles list; profiles status -type enrollment 2>&1 | head -4; $S profiles show -type enrollment 2>&1 | head -6; $S mdmclient QueryInstalledProfiles 2>&1 | head -10; $S mdmclient QueryCertificates 2>&1 | head -5; ls "/Library/Managed Preferences" /var/db/ConfigurationProfiles 2>&1 | head -6; defaults read /Library/Preferences/com.apple.SoftwareUpdate 2>&1 | head -8'
  t A09 "обновления ОС" 'softwareupdate --history 2>&1 | head -8; softwareupdate --schedule 2>&1 | head -2; $S softwareupdate --list-full-installers 2>&1 | head -6' 150
  t A10 "Spotlight" 'mdutil -s / 2>&1; mdutil -a -s 2>&1 | head -6; mdfind -onlyin /System/Applications Calculator | head -2; mdls /System/Applications/Calculator.app 2>&1 | head -8'
  t A11 "состояние дисков" 'diskutil verifyVolume / 2>&1 | tail -6; diskutil info disk0 | grep -E "SMART|Solid State|Protocol|Device / Media Name"; diskutil apfs list | grep -E "Capacity|Sealed|FileVault" | head -6' 180
  t A12 "каталоги, AD и Kerberos (наличие инструментов)" 'dsconfigad -show 2>&1 | head -4; klist 2>&1 | head -3; dscl /Search -list /Users 2>&1 | head -3; for c in kinit klist smbutil mount_smbfs mount_nfs ldapsearch dsconfigad dsmemberutil showmount; do printf "%s: " $c; command -v $c || echo "нет"; done; dsmemberutil checkmembership -U $me -G admin'
  t A13 "удалённое управление и службы" '$S systemsetup -getremotelogin 2>&1 | head -1; launchctl print-disabled system 2>&1 | head -5; $S launchctl print system 2>&1 | head -8; ls /System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources 2>&1 | head -4'
  t A14 "сертификаты и доверие" 'security find-certificate -a -c Apple /System/Library/Keychains/SystemRootCertificates.keychain 2>&1 | grep labl | head -3; security dump-trust-settings -d 2>&1 | head -3; openssl version; curl --version | head -1; ls /etc/ssl 2>&1 | head -3'
  t A15 "группы и учётки" 'dscl . -list /Groups | head -8; dscl . -list /Users UniqueID | head -6; dscl . -read /Groups/staff 2>&1 | head -4; id -P $me | cut -d: -f1-3'
  t A16 "что собирать в тикет" 'ls /Library/Logs/DiagnosticReports "$HOME/Library/Logs/DiagnosticReports" 2>&1 | head -4; ls /var/log | head -6; system_profiler SPDiagnosticsDataType 2>&1 | head -6; log show --last 5m --predicate "process == \"kernel\"" --style compact 2>&1 | head -3' 90
  t A17 "spindump и fs_usage" '$S spindump -h 2>&1 | head -5; $S spindump Finder 1 10 -file "$T/spin.txt" 2>&1 | tail -2; ls -l "$T/spin.txt" 2>&1 | cut -c1-60; $S fs_usage -w -f filesys -t 2 2>&1 | head -4' 60
fi

if [ "$mode" = "risky" ]; then
  t B01 "systemsetup: Remote Login и часовой пояс (с возвратом)" 'old=$($S systemsetup -gettimezone 2>&1 | sed "s/.*: //"); echo "tz=$old"; $S systemsetup -getremotelogin 2>&1 | head -1; $S systemsetup -setremotelogin on 2>&1 | head -2; $S systemsetup -getremotelogin 2>&1 | head -1; $S systemsetup -setremotelogin off 2>&1 | head -2; $S systemsetup -getremotelogin 2>&1 | head -1; $S systemsetup -settimezone Europe/Berlin 2>&1 | head -1; $S systemsetup -gettimezone 2>&1 | head -1; $S systemsetup -settimezone "$old" 2>&1 | head -1; $S systemsetup -gettimezone 2>&1 | head -1'
  t B02 "pmset: изменение и возврат" 'old=$(pmset -g | awk "/displaysleep/ {print \$2}"); echo "old=$old"; $S pmset -a displaysleep 7; pmset -g | grep displaysleep; $S pmset -a displaysleep "$old"; pmset -g | grep displaysleep'
  t B03 "CUPS: виртуальный принтер" 'lpadmin -p LabPrinter -E -v file:///dev/null -m raw 2>&1 | head -2; lpstat -p 2>&1 | head -3; echo test > "$T/p.txt"; lp -d LabPrinter "$T/p.txt" 2>&1 | head -2; lpstat -o 2>&1 | head -2; cancel -a LabPrinter 2>&1 | head -1; lpadmin -x LabPrinter 2>&1 | head -1; lpstat -p 2>&1 | head -2'
  t B04 "Keychain: временная связка, секрет в аргументах, сертификат" 'k="$T/lab.keychain-db"; security create-keychain -p labpass "$k" 2>&1 | head -1; security add-generic-password -a lab -s labsvc -w secret-in-argv -A "$k" 2>&1 | head -1; security find-generic-password -s labsvc -w "$k" 2>&1 | head -1; openssl req -x509 -newkey rsa:2048 -nodes -keyout "$T/k.pem" -out "$T/c.pem" -subj /CN=lab.example.test -days 1 2>/dev/null; security verify-cert -c "$T/c.pem" 2>&1 | head -2; security add-trusted-cert -d -r trustRoot -k "$k" "$T/c.pem" 2>&1 | head -2; security verify-cert -c "$T/c.pem" 2>&1 | head -2; security delete-keychain "$k" 2>&1 | head -1; ls "$k" 2>&1 | head -1'
  t B05 "профиль конфигурации: установка из CLI и открытие" 'printf "%s\n" "<?xml version=\"1.0\" encoding=\"UTF-8\"?><!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\"><plist version=\"1.0\"><dict><key>PayloadType</key><string>Configuration</string><key>PayloadVersion</key><integer>1</integer><key>PayloadIdentifier</key><string>com.example.profile.test</string><key>PayloadUUID</key><string>00000000-0000-4000-8000-0000000000AA</string><key>PayloadDisplayName</key><string>Lab Test Profile</string><key>PayloadContent</key><array/></dict></plist>" > "$T/test.mobileconfig"; plutil -lint "$T/test.mobileconfig"; $S profiles install -type configuration -path "$T/test.mobileconfig" 2>&1 | head -4; $S profiles remove -identifier com.example.profile.test 2>&1 | head -3; profiles list 2>&1 | head -3'
  t B06 "/etc/hosts: локальная подмена имени и откат" 'cp /etc/hosts "$T/hosts.bak"; echo "192.0.2.77 lab.example.test" | $S tee -a /etc/hosts >/dev/null; dscacheutil -q host -a name lab.example.test 2>&1 | head -3; ping -c 1 -t 2 lab.example.test 2>&1 | head -2; $S cp "$T/hosts.bak" /etc/hosts; dscacheutil -q host -a name lab.example.test 2>&1 | head -2; diff -q "$T/hosts.bak" /etc/hosts && echo hosts-restored'
  t B07 "launchctl disable/enable" '$S launchctl disable system/com.example.labsvc 2>&1 | head -1; launchctl print-disabled system 2>&1 | grep -c labsvc; $S launchctl enable system/com.example.labsvc 2>&1 | head -1; launchctl print-disabled system 2>&1 | grep labsvc | head -2'
  t B08 "sudoers: проверка синтаксиса без применения" 'printf "bad line here\n" > "$T/s1"; $S visudo -cf "$T/s1" 2>&1 | head -3; printf "%s ALL=(ALL) NOPASSWD: /usr/bin/true\n" "$me" > "$T/s2"; $S visudo -cf "$T/s2" 2>&1 | head -2'
  t B09 "метаданные при копировании: cp, cp -p, ditto" 'cd "$T"; echo x > a; xattr -w com.example.test value a; cp a b; cp -p a c; ditto a d; for f in a b c d; do printf "%s: " $f; xattr -l $f | tr "\n" " "; echo; done; rsync --version | head -1'
  t B10 "FileVault и журнал" '$S fdesetup list 2>&1 | head -3; $S fdesetup isactive 2>&1 | head -1; $S log collect --last 1m --output "$T/lc.logarchive" 2>&1 | tail -2; du -sh "$T/lc.logarchive" 2>&1 | head -1'
  t B11 "профиль: открыть .mobileconfig (уведомление системы)" 'open "$T/test.mobileconfig" 2>&1 | head -2; sleep 5; echo opened' 30
  shot B11-profile-opened 6
  t B12 "Wi-Fi: питание и порты (если есть)" 'networksetup -listallhardwareports | grep -c "Wi-Fi"; networksetup -getairportpower en1 2>&1 | head -1' 20
fi

printf '\nКонец (%s)\n' "$mode" >> "$log"
rm -rf "$T" 2>/dev/null || true
ls -l "$log"
