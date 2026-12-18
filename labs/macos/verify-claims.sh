#!/usr/bin/env bash
# verify-claims.sh — прогон проверяемых утверждений глав на настоящей macOS (раннер GitHub Actions).
# Только чтение и временные файлы в mktemp -d; ничего не меняет в системе. Результат: <outdir>/claims.txt
# Использование: bash labs/macos/verify-claims.sh <каталог-результата>
set -u
OUT="${1:?укажите каталог результата}"
mkdir -p "$OUT"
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
grep -V | head -2
sed --version
sed -i 's/a/b/' dup.txt
sed -i '' 's/a/b/' dup.txt && cat dup.txt
printf 'a\na\nb\n' > dup.txt; sed -i.bak 's/a/b/' dup.txt && ls dup.txt* && cat dup.txt
printf 'x y\n' | sed 's/ /\n/' | od -c | head -3
printf 'x y\n' | sed 's/ /\\n/'
printf 'x y\n' | sed $'s/ /\\\n/'
echo aab | sed 's/a\+/X/'
echo aab | sed -E 's/a+/X/'
echo 'a+b' | sed 's/a+b/OK/'
awk --version
awk -version
awk 'BEGIN{print length("привет")}' 
LC_ALL=en_US.UTF-8 awk 'BEGIN{print length("привет")}'
LC_ALL=C awk 'BEGIN{print length("привет")}'
awk 'BEGIN{print gensub(/a/,"b","g","aaa")}'
awk 'BEGIN{print strftime("%Y")}'
awk 'BEGIN{n=asort(a)}'
sort --version | head -1
sort -h nums.txt
sort -V vers.txt
sort -n nums.txt
printf 'a\na\nb\n' | uniq -c | cat -A
: | xargs echo ran
: | xargs -r echo ran
find tree -name '*.txt' -print0 | xargs -0 echo
printf 'a\nb\n' | xargs -I{} echo item-{}
printf '1 2 3\n' | xargs -n1 echo
date -d yesterday
date -v-1d +%F
date -u -r 0 +%F
stat -c %a /etc
stat -f "%Lp" /etc
stat -f "%Sp %Su" /etc
grep -P a /dev/null
echo aab | grep -o 'a*'
echo 'a-b' | grep -ow 'a'
grep -r x tree
grep -R x tree
cut -c1-3 ru.txt
LC_ALL=en_US.UTF-8 cut -c1-3 ru.txt
LC_ALL=C cut -c1-3 ru.txt
echo $LANG; locale | head -3
readlink -f /tmp
readlink /var
realpath /tmp
head -n -1 dup.txt
tac dup.txt
shuf --version
seq 1 3
base64 -D <<< "YQo="
base64 -d <<< "YQo="
du -sh --apparent-size /etc
ls --color /etc
ls -G -d /etc
cp -c dup.txt dup.clone && ls dup.clone
mktemp -d -t abc
perl -v | head -2
printf 'a\n' > p.txt; perl -pi -e 's/a/b/' p.txt && cat p.txt
echo 'ab' | tr a-z A-Z
echo -e 'a\tb' | od -c | head -2
sh -c "echo -e 'a\\tb'" | od -c | head -2
bash --version | head -1
bash -c 'declare -A m; m[a]=1; echo ${m[a]}'
bash -c 'x=Abc; echo ${x,,}'
bash -c 'mapfile -t a < /dev/null; echo ok'
zsh --version
zsh -c 'echo $ZSH_VERSION; setopt | head -3'
printf 'b\na\n' | sort | comm -12 - <(printf 'a\n')
split --help 2>&1 | head -3
tar --version | head -1
tar -tf /dev/null 2>&1 | head -2
rsync --version | head -1
diff --version | head -1
find --version
find tree -maxdepth 1 -type l
find tree -L
ls -lO /usr 2>&1 | head -3
chflags --help 2>&1 | head -2
xattr -l /bin/ls
mdls -name kMDItemKind /bin/ls
mdfind -count -name hosts
mdutil -s /
diskutil list | head -30
diskutil apfs list | head -40
diskutil apfs listUsers /
diskutil apfs listCryptoUsers /
diskutil info / | head -30
diskutil list -plist | head -5
fdesetup status
fdesetup isactive
fdesetup list
sudo -n sysadminctl -secureTokenStatus "$(id -un)"
bless --info
nvram -p | head -5
system_profiler SPHardwareDataType | head -20
system_profiler SPHardwareDataType | grep -i activation
system_profiler SPPrintersDataType
system_profiler SPPowerDataType | head -30
system_profiler SPStorageDataType | head -30
system_profiler SPUSBDataType | head -10
system_profiler SPBluetoothDataType | head -10
system_profiler SPNetworkDataType | head -20
system_profiler SPSoftwareDataType
system_profiler -listDataTypes | head -40
softwareupdate --history | head -10
softwareupdate -l
softwareupdate --list-full-installers | head -12
softwareupdate --help 2>&1 | head -30
tmutil version
tmutil listlocalsnapshots /
tmutil destinationinfo
tmutil listbackups
profiles list
profiles status -type enrollment
profiles -P
csrutil status
spctl --status
spctl --assess -vv /Applications/Safari.app
kmutil showloaded | head -5
systemextensionsctl list
dscl . -list /Users | head -10
dscl . -read /Users/root UserShell
dseditgroup -o checkmember -m "$(id -un)" admin
id -Gn
scutil --dns | head -25
scutil --proxy | head -10
scutil --get ComputerName
scutil --get LocalHostName
networksetup -listallnetworkservices
networksetup -listallhardwareports | head -12
networksetup -getdnsservers Ethernet
networksetup -getinfo Ethernet
pmset -g
pmset -g batt
pmset -g assertions | head -12
pmset -g log | head -5
caffeinate -h 2>&1 | head -3
networkQuality -h 2>&1 | head -5
ifconfig -l
ifconfig lo0 | head -4
netstat -rn | head -8
route -n get default
lsof -nP -iTCP -sTCP:LISTEN | head -5
arp -a | head -3
ping -c1 127.0.0.1
traceroute -m1 127.0.0.1
dig +short example.com
nslookup example.com | head -6
host example.com
dns-sd -h 2>&1 | head -3
smbutil 2>&1 | head -3
mount_nfs 2>&1 | head -2
showmount -e 127.0.0.1 2>&1 | head -2
curl --version | head -2
openssl version
nc -h 2>&1 | head -3
nc -z -w1 127.0.0.1 1; echo rc=$?
ssh -V
ssh-keygen -q -t ed25519 -N '' -f k && ls k k.pub
sudo -n sshd -T | head -3
sudo -n pfctl -s info | head -4
sudo -n systemsetup -getremotelogin
sudo -n systemsetup -getcomputersleep
sudo -n systemsetup -gettimezone
sudo -n systemsetup -getnetworktimeserver
lpstat -p -d
lpstat -t
lpoptions -l | head -3
cupsctl
lpinfo -v | head -5
sw_vers -productVersionExtra
sw_vers -buildVersion
sysctl hw.model hw.memsize machdep.cpu.brand_string kern.osversion
sysctl kern.boottime kern.hv_support
sysctl sysctl.proc_translated
sysctl -n kern.hv_vmm_present
arch
arch -x86_64 uname -m
pgrep -l oahd
ls /Library/Apple/usr/libexec/oah 2>&1 | head -3
ls /System/Library/Frameworks/Virtualization.framework | head -3
ls /System/Library/Frameworks/Hypervisor.framework | head -3
ioreg -c IOPlatformExpertDevice -d 2 | head -25
ioreg -l -w0 | head -c 1500
vm_stat | head -5
top -l 1 -n 3 | head -12
ps -axo pid,ppid,comm | head -5
ps -p 1 -o pid,ppid,comm
launchctl print system | head -20
launchctl list | head -5
launchctl print "gui/$(id -u)" | head -20
launchctl print-disabled system | head -5
launchctl managername
log show --last 1m --style compact | head -5
log help 2>&1 | head -5
log stats | head -8
log config --status
ls /Library/Logs/DiagnosticReports | head -3
ls ~/Library/Logs | head -5
ls /var/log | head -10
spindump -h 2>&1 | head -3
sample 2>&1 | head -3
vmmap -summary $$ | head -8
otool -L /bin/ls
otool -hv /bin/ls
lipo -info /bin/ls
file /bin/ls
vtool -show /bin/ls | head -8
nm -m /bin/ls | head -3
dyld_info -platform /bin/ls
codesign -dv --verbose=4 /bin/ls
codesign --verify --deep --strict --verbose=2 /bin/ls
codesign -dv /Applications/Safari.app
pkgutil --pkgs | head -5
pkgutil --help 2>&1 | head -5
lldb --version
xcodebuild -version
xcrun --show-sdk-path
xcrun --show-sdk-version
xcode-select -p
xcrun notarytool --version
xcrun stapler 2>&1 | head -3
swift --version
clang --version | head -2
git --version
brew --version
python3 --version
plutil -p /System/Library/CoreServices/SystemVersion.plist
plutil -lint /System/Library/CoreServices/SystemVersion.plist
defaults read com.apple.finder 2>&1 | head -5
defaults domains | head -c 300
defaults read NSGlobalDomain AppleLanguages
echo "int main(void){return 0;}" > h.c; clang h.c -o h && ./h; echo run-rc=$?; codesign -dv h 2>&1 | head -5
codesign -s - -f h && codesign -dv h 2>&1 | head -8
codesign --verify --verbose h
xattr -w com.apple.quarantine "0083;5f8f0000;Safari;" h && xattr -l h
spctl --assess --type execute -vv h
hdiutil create -size 4m -fs APFS -volname T t.dmg && hdiutil attach t.dmg -nobrowse && ls /Volumes/T && hdiutil detach /Volumes/T
hdiutil help 2>&1 | head -3
ditto --help 2>&1 | head -3
security list-keychains
security default-keychain
security find-certificate -a -c "Apple Root CA" /System/Library/Keychains/SystemRootCertificates.keychain | grep -c labl
security find-generic-password -s nonexistent-service-xyz
security authorizationdb read system.preferences 2>&1 | head -3
tccutil help 2>&1 | head -3
sqlite3 -version
git -C "$W" init -q x && git -C x config --list --show-origin | head -3
env | grep -c ^
echo "$SHELL"; ps -p $$ -o comm=
who -b
uptime
last -3
sudo -n -l | head -5
sudo -V | head -1
visudo -c 2>&1 | head -2
EOF

echo "готово: $REP ($(wc -l < "$REP") строк)"
