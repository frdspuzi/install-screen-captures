#!/bin/bash
# run.sh <ms|en> <iOS major>
set -x
cd "$(dirname "$0")"
LANG_=$1; MAJOR=$2; mkdir -p /tmp/shots
xcodebuild -version > /tmp/shots/versions.txt
xcrun simctl list devices available >> /tmp/shots/versions.txt
UDID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
want=['iPhone 17','iPhone 16','iPhone 18 Pro','iPhone 17 Pro']
all=[(r,d) for r,ds in json.load(sys.stdin)['devices'].items() if 'iOS-$MAJOR-' in r for d in ds]
all.sort(key=lambda x:(int(x[0].split('-')[-1]) * (1 if '$MAJOR' == '26' else -1), want.index(x[1]['name']) if x[1]['name'] in want else 9))  # the oldest iOS 26 (26.4 does not paint), else the newest
print(all[0][1]['udid'])")
[ "$LANG_" = ms ] && LOCALE=ms_MY CODE=ms-MY || LOCALE=en_MY CODE=en-MY
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID"
xcrun simctl spawn "$UDID" defaults write "Apple Global Domain" AppleLanguages -array "$CODE"
xcrun simctl spawn "$UDID" defaults write "Apple Global Domain" AppleLocale -string "$LOCALE"
xcrun simctl shutdown "$UDID"; xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID"
xcrun simctl ui "$UDID" appearance light
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName ""
which xcodegen || brew install xcodegen || { curl -sL -o /tmp/xg.zip https://github.com/yonaskolb/XcodeGen/releases/latest/download/xcodegen.zip && unzip -q /tmp/xg.zip -d /tmp/xg && export PATH="/tmp/xg/xcodegen/bin:$PATH"; }
xcodegen generate
xcodebuild build-for-testing -project Captures.xcodeproj -scheme UITests -destination "id=$UDID" -derivedDataPath /tmp/dd | tail -15
xcrun simctl openurl "$UDID" https://carimakanhalal.com/
sleep 15
# Safari on the simulator quits or misses a tap now and then: start over until the installed app has opened.
for try in 1 2 3 4; do
  rm -f /tmp/shots/*.png /tmp/shots/0*.txt /tmp/shots/fail* /tmp/shots/taps.txt
  TEST_RUNNER_PAGE_LANG=$LANG_ xcodebuild test-without-building -project Captures.xcodeproj -scheme UITests -destination "id=$UDID" -derivedDataPath /tmp/dd | grep -v "Get all elements\|Checking existence" | tail -40
  [ -f /tmp/shots/08-app.png ] && break
  # Once Safari has crashed its pages stay blank: restart the phone.
  xcrun simctl shutdown "$UDID"; xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID"; sleep 20
  xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 --operatorName ""
  xcrun simctl openurl "$UDID" https://carimakanhalal.com/; sleep 15
done
xcrun simctl io "$UDID" screenshot /tmp/shots/zz-end.png
