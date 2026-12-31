#!/bin/bash
# run.sh <ms|en> <iOS major, or major-minor: 27-2>
PS4='+ $(date +%T) '; set -x
# On the iOS 27 Mac a setup step sometimes hangs for most of an hour: every one gets a limit (macOS has no `timeout`).
limit() { perl -e 'alarm shift; exec @ARGV or die' "$@"; }
xcrun() { limit 240 /usr/bin/xcrun "$@"; }
cd "$(dirname "$0")"
sudo mdutil -a -i off  # the Mac's own search indexing competes with the phone
# On iOS 27 openurl sometimes never returns: do not wait for it.
open_site() { xcrun simctl openurl "$UDID" "$URL" & sleep 25; }
LANG_=$1; MAJOR=$2; TEST=${3:-InstallTests}; URL=${4:-https://carimakanhalal.com/}; mkdir -p /tmp/shots
xcodebuild -version > /tmp/shots/versions.txt
xcrun simctl list devices available >> /tmp/shots/versions.txt
UDID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
want=['iPhone 17','iPhone 16','iPhone 18 Pro','iPhone 17 Pro','iPhone 17e']
all=[(r,d) for r,ds in json.load(sys.stdin)['devices'].items() if 'iOS-$MAJOR-' in r+'-' for d in ds]
all=[x for x in all if x[1]['name'] in want]
all.sort(key=lambda x:(int(x[0].split('-')[-1]), want.index(x[1]['name'])))  # the oldest of this iOS: 26.4 does not paint
print(all[0][1]['udid'])")
[ "$LANG_" = ms ] && LOCALE=ms_MY CODE=ms-MY || LOCALE=en_MY CODE=en-MY
limit 900 /usr/bin/xcrun simctl boot "$UDID"; limit 900 /usr/bin/xcrun simctl bootstatus "$UDID"
# The language is set inside the running phone, then it starts again (written to its files from outside, it is ignored). Never go on in the wrong one.
for i in 1 2 3; do
  xcrun simctl spawn "$UDID" defaults write "Apple Global Domain" AppleLanguages -array "$CODE"
  xcrun simctl spawn "$UDID" defaults write "Apple Global Domain" AppleLocale -string "$LOCALE"
  xcrun simctl shutdown "$UDID"; limit 900 /usr/bin/xcrun simctl boot "$UDID"; limit 900 /usr/bin/xcrun simctl bootstatus "$UDID"
  xcrun simctl spawn "$UDID" defaults read "Apple Global Domain" AppleLanguages | tee /tmp/shots/language.txt; grep -q "$CODE" /tmp/shots/language.txt && break
done
grep -q "$CODE" /tmp/shots/language.txt || { echo "the phone is not in $CODE"; exit 1; }
xcrun simctl ui "$UDID" appearance light
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName ""
which xcodegen || HOMEBREW_NO_AUTO_UPDATE=1 limit 300 brew install xcodegen || { curl -sL -o /tmp/xg.zip https://github.com/yonaskolb/XcodeGen/releases/latest/download/xcodegen.zip && unzip -q /tmp/xg.zip -d /tmp/xg && export PATH="/tmp/xg/xcodegen/bin:$PATH"; }
xcodegen generate
for build in 1 2 3; do
  limit 900 xcodebuild build-for-testing -project Captures.xcodeproj -scheme UITests -destination "id=$UDID" -derivedDataPath /tmp/dd | tail -15
  ls /tmp/dd/Build/Products/*.xctestrun && break
done
# Let the phone finish its first-start work, at most 45 minutes, and note what keeps the Mac busy.
for i in $(seq 90); do [ "$(sysctl -n vm.loadavg | awk '{print int($2)}')" -lt 25 ] && break; [ $((i % 10)) = 1 ] && { uptime; ps -Aro %cpu,comm | head -12; }; sleep 30; done; uptime
open_site
# Safari on the simulator quits or misses a tap now and then: start over until the installed app has opened.
for try in 1 2 3 4; do
  xcrun simctl location "$UDID" set 3.1579,101.7116 & sleep 3
  rm -f /tmp/shots/*.png /tmp/shots/0*.txt /tmp/shots/fail* /tmp/shots/taps.txt
  TEST_RUNNER_PAGE_LANG=$LANG_ limit 2000 xcodebuild test-without-building -project Captures.xcodeproj -scheme UITests -only-testing:UITests/$TEST -test-timeouts-enabled YES -default-test-execution-time-allowance 1800 -maximum-test-execution-time-allowance 1800 -destination "id=$UDID" -derivedDataPath /tmp/dd | grep -v "Get all elements\|Checking existence" | tail -40
  ls /tmp/shots/08-*.png && break
  # Once Safari has crashed its pages stay blank: restart the phone.
  xcrun simctl shutdown "$UDID"; xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID"; sleep 20
  xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName ""
  open_site
done
xcrun simctl io "$UDID" screenshot /tmp/shots/zz-end.png
