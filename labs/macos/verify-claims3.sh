#!/usr/bin/env bash
# verify-claims3.sh — третья серия: прогон проверяемых утверждений глав на настоящей macOS (раннер GitHub Actions).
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
ssh -V
ssh -G github.com | head -5
which ssh-copy-id; echo rc=$?
scp -h 2>&1 | head -3
ls /nonexistent-xyz; echo rc=$?
which lscpu free; echo rc=$?
ls /proc 2>&1 | head -2
zsh -c 'type ls; type cd'
bash -c 'type ls; type cd'
mktemp; echo rc=$?
which jq; echo rc=$?
/usr/libexec/ApplicationFirewall/socketfilterfw --help 2>&1 | head -12
/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate
/usr/libexec/ApplicationFirewall/socketfilterfw --getstealthmode
lsof +L1 2>&1 | head -3
defaults read com.apple.finder AppleShowAllFiles
sudo -n sfltool dumpbtm 2>&1 | head -5
pkgutil --pkg-info com.apple.pkg.CLTools_Executables 2>&1 | head -4
ls /var/db/receipts | head -3
ls -l /usr/lib/libncurses.5.4.dylib 2>&1 | head -2
which crontab; crontab -l 2>&1 | head -2
networksetup -getairportnetwork en1
printf '{"a":[1]}' > j.json; plutil -p - < j.json
plutil -extract a.0 raw j.json
security show-keychain-info "$HOME/Library/Keychains/login.keychain-db" 2>&1 | head -3
security list-keychains -d user
osascript -e 'tell application "Finder" to get name' 2>&1 | head -2
osascript -e 'return 1+1'
scutil --get HostName; echo rc=$?
/usr/libexec/PlistBuddy -c "Print :ProductName" /System/Library/CoreServices/SystemVersion.plist
plutil -extract ProgramArguments.0 raw /System/Library/LaunchDaemons/ssh.plist
xcrun stapler validate /Applications/Safari.app 2>&1 | head -3
launchctl print system/com.apple.cfprefsd.xpc.daemon 2>&1 | head -12
shortcuts list 2>&1 | head -3
shortcuts --help 2>&1 | head -6
ls "/System/Applications/Utilities/Script Editor.app" 2>&1 | head -2
xcrun simctl list runtimes 2>&1 | head -5
xcodebuild -showsdks 2>&1 | head -8
which perf valgrind; echo rc=$?
ls /Library/Developer/CommandLineTools 2>&1 | head -3
brew --prefix
brew --repository
sample Finder 1 2>&1 | head -12
sysctl -a 2>/dev/null | grep -c .
system_profiler SPInstallHistoryDataType 2>&1 | grep -i -m3 xprotect
sudo -n mdutil -s / 2>&1 | head -3
systemsetup -h 2>&1 | head -2
ls -l /Library/Preferences/com.apple.SoftwareUpdate.plist
defaults read /Library/Preferences/com.apple.SoftwareUpdate 2>&1 | head -6
softwareupdate -h 2>&1 | head -2
lpadmin -h 2>&1 | head -3
printf 'a b\n' | awk '{print $2}'
date +%Y%m%d-%H%M%S
du -sh /etc
echo a | wc -l
ls -ldO /usr/local 2>&1
ls -le /etc 2>&1 | head -3
sudo -n log show --last 1m --predicate 'subsystem == "com.apple.sandbox"' 2>&1 | head -3
sudo -n log show --last 5m --predicate 'process == "tccd"' 2>&1 | head -3
tccutil reset All com.example.nonexistent 2>&1 | head -2
sw_vers -productName
uname -v
sysctl kern.version
sysctl machdep.cpu.features 2>&1 | head -1
sysctl hw.ncpu hw.physicalcpu hw.logicalcpu
/usr/bin/vm_stat | head -3
nettop -h 2>&1 | head -3
fs_usage -h 2>&1 | head -3
sudo -n fs_usage -w -t 1 2>&1 | head -3
iostat -c 1 2>&1 | head -3
ioreg -p IODeviceTree -l -w0 2>&1 | head -c 300
kmutil --help 2>&1 | head -3
sudo -n kmutil showloaded --collection boot 2>&1 | head -2
launchctl blame system/com.apple.cfprefsd.xpc.daemon 2>&1 | head -2
launchctl help 2>&1 | head -4
launchctl version
uuidgen
EOF

echo "готово: $REP ($(wc -l < "$REP") строк)"
