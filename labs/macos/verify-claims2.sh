#!/usr/bin/env bash
# verify-claims2.sh — вторая серия: прогон проверяемых утверждений глав на настоящей macOS (раннер GitHub Actions).
# Только чтение и временные файлы в mktemp -d; ничего не меняет в системе. Результат: <outdir>/claims.txt
# Использование: bash labs/macos/verify-claims.sh <каталог-результата>
set -u
OUT="${1:?укажите каталог результата}"
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
REP="$OUT/claims.txt"
: > "$REP"
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT
cd "$W" || exit 1

t() {
  printf '=== %s\n' "$1" >> "$REP"
  perl -e 'alarm 90; exec "bash","-c",$ARGV[0]' "$1" 2>&1 | head -c 5000 >> "$REP"
  printf '\n[exit %s]\n' "${PIPESTATUS[0]}" >> "$REP"
}

# --- фикстуры ---
printf 'a\na\nb\n' > dup.txt
printf 'aab\na+b\n' > re.txt
printf 'привет мир\n' > ru.txt
printf 'one two\nthree\n' > words.txt
mkdir -p tree/sub && echo x > tree/sub/f.txt && ln -s sub tree/link
printf 'a b.txt' > 'a b.txt'
printf '10\n9\n100\n1K\n2M\n' > nums.txt
printf '1.10\n1.2\n1.9\n' > vers.txt
echo "# версия окружения" >> "$REP"
sw_vers >> "$REP" 2>&1
uname -srm >> "$REP" 2>&1

while IFS= read -r c; do
  [ -n "$c" ] && t "$c"
done <<'EOF'
type -a openssl
/usr/bin/openssl version
which ldd; command -v strace; echo "rc=$?"
printf 'a\r\n' | sed 's/\r$//' | od -c | head -2
printf 'a\r\n' | tr -d '\r' | od -c | head -2
iconv -l | head -3
printf 'e\314\201\n' | iconv -f UTF-8-MAC -t UTF-8 | od -c | head -2
printf 'x' > f; xattr -w k v f; tar cf a.tar f; tar tf a.tar; COPYFILE_DISABLE=1 tar cf b.tar f; tar tf b.tar
defaults read com.apple.desktopservices
ls -l /System/Library/Sandbox/rootless.conf; head -5 /System/Library/Sandbox/rootless.conf
sudo -n sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" .tables
sqlite3 "$HOME/Library/Application Support/com.apple.TCC/TCC.db" .tables
ls /var/log/cups; ls -l /var/log/cups/error_log
log show --last 10m --predicate 'process == "cupsd"' | head -3
log show --last 1m --style compact | awk 'NR>1{print $3}' | sort | uniq -c | sort -rn | head -8
sudo -n lsmp -p $$ | head -5
ls /System/Library/dyld | head -5
ls /System/Volumes/Preboot/Cryptexes/OS/System/Library/dyld | head -5
dyld_shared_cache_util -h 2>&1 | head -3
otool -l /bin/ls | grep -c LC_ENCRYPTION
otool -l /Applications/Safari.app/Contents/MacOS/Safari | grep -c LC_ENCRYPTION
sudo -n wdutil info | head -12
sudo -n powermetrics -n1 --samplers cpu_power | head -5
ls -l /usr/libexec/mdmclient
sudo -n /usr/libexec/mdmclient 2>&1 | head -5
mdutil -sa
system_profiler SPDisplaysDataType | head -12
pmset -g log | sed -n 1,12p
which ggrep gsed gawk; echo "rc=$?"
printf 'a\na\nb\n' | uniq -c | od -c | head -3
find -name '*.nonexistent' 2>&1 | head -2
echo 'é' | sed 's/./X/g'
date -j -f "%Y-%m-%d" "2026-12-18" +%s
networksetup -getairportpower en1
sntp -d time.apple.com 2>&1 | head -3
xcrun --find swift
xcrun --find notarytool
softwareupdate --schedule
swift -e 'print(1+1)' 2>&1 | head -3
sudo -n spctl --status
sudo -n spctl --list 2>&1 | head -3
codesign -d --entitlements - /bin/ls 2>&1 | head -3
codesign -dvv /usr/bin/ssh 2>&1 | head -6
security verify-cert -h 2>&1 | head -2
security find-identity -v -p codesigning
tmutil version
tmutil status
diskutil apfs list | grep -c "FileVault"
diskutil info -plist / | grep -c Encryption
asr help 2>&1 | head -2
kextstat 2>&1 | head -2
ls /Library/Extensions | head -3
ls /Library/Application\ Support | head -5
ls /Library/Preferences | head -5
ls /Library/LaunchDaemons | head -5
ls /System/Library/LaunchDaemons | wc -l
defaults read /Library/Preferences/com.apple.loginwindow 2>&1 | head -5
sudo -n dscl . -read /Groups/admin GroupMembership
sudo -n dscl . -read /Users/root AuthenticationAuthority 2>&1 | head -2
sudo -n sysadminctl -guestAccount status 2>&1 | head -2
sudo -n sysadminctl -screenLock status 2>&1 | head -2
sudo -n pmset -g custom | head -8
sudo -n systemsetup -getsleep
sudo -n systemsetup -getwakeonnetworkaccess
sudo -n systemsetup -getrestartfreeze
sudo -n softwareupdate --background 2>&1 | head -3
sudo -n log config --status
mdfind -onlyin /Applications -name Safari
launchctl print system/com.apple.mdmclient 2>&1 | head -5
launchctl print system/com.openssh.sshd 2>&1 | head -5
sudo -n launchctl print system/com.apple.cupsd 2>&1 | head -5
EOF

echo "готово: $REP ($(wc -l < "$REP") строк)"
