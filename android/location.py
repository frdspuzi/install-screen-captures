"""Say no to location in Chrome, then turn it on again. Usage: location.py <ms|en>"""
import os, re, subprocess, sys, time
import xml.etree.ElementTree as ET
LANG, OUT = sys.argv[1], '/tmp/shots'
os.makedirs(OUT, exist_ok=True)


def adb(*a, raw=False):
    r = subprocess.run(['adb', *a], capture_output=True, timeout=120).stdout
    return r if raw else r.decode(errors='replace')


def sh(c): return adb('shell', c)


def screen():
    for _ in range(4):
        sh('uiautomator dump /sdcard/u.xml')
        x = sh('cat /sdcard/u.xml')
        wait = re.search(r'resource-id="android:id/aerr_wait"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', x)
        if not wait: break
        a, b, c, d = map(int, wait.groups())  # "Pixel Launcher isn't responding": wait
        sh(f'input tap {(a + c) // 2} {(b + d) // 2}'); time.sleep(3)
    return x[x.find('<?xml'):]


def shot(name):
    time.sleep(2)
    x = screen()  # first, so an error on top is gone from the picture
    open(f'{OUT}/{name}.png', 'wb').write(adb('exec-out', 'screencap', '-p', raw=True))
    open(f'{OUT}/{name}.xml', 'w').write(x)


def tap(*words, wait=15, begins=True):
    until = time.time() + wait
    while time.time() < until:
        try: nodes = list(ET.fromstring(screen()).iter('node'))
        except ET.ParseError: nodes = []
        for exact in (True, False) if begins else (True,):
          for w in words:
            for n in nodes:
                for v in (n.get('text', ''), n.get('content-desc', ''), n.get('resource-id', '')):
                    if v.lower() == w.lower() or (not exact and v.lower().startswith(w.lower()) and len(v) < len(w) + 25):
                        a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds')))
                        if c <= a or d <= b: continue
                        open(f'{OUT}/taps.txt', 'a').write(f'{v} | {a} {b} {c} {d}\n')
                        sh(f'input tap {(a + c) // 2} {(b + d) // 2}')
                        return True
        time.sleep(1)
    print('not found', words)
    return False


adb('root'); time.sleep(3); adb('wait-for-device')
sh(f'setprop persist.sys.locale {"ms-MY" if LANG == "ms" else "en-US"}')
adb('reboot'); time.sleep(10); adb('wait-for-device')
for _ in range(60):
    if '1' in sh('getprop sys.boot_completed'): break
    time.sleep(3)
time.sleep(40)
adb('root'); time.sleep(3); adb('wait-for-device')
sh('cmd uimode night no; settings put global window_animation_scale 1')
sh('settings put global sysui_demo_allowed 1')
for c in ('enter', 'clock -e hhmm 0941', 'battery -e level 100 -e plugged false', 'network -e wifi show -e level 4 -e fully true', 'notifications -e visible false'):
    sh(f'am broadcast -a com.android.systemui.demo -e command {c}')
sh("echo 'chrome --disable-fre --no-default-browser-check --no-first-run' > /data/local/tmp/chrome-command-line; am set-debug-app --persistent com.android.chrome")
open(f'{OUT}/versions.txt', 'w').write(sh('dumpsys package com.android.chrome | grep versionName; getprop ro.build.version.release; getprop persist.sys.locale; wm size; wm density'))

LOC = ('Location', 'Lokasi')
MENU = 'com.android.chrome:id/menu_button'


def scroll_to(*words, turns=6):
    for _ in range(turns):
        x = screen()
        if any(f'"{w}"' in x for w in words): return
        sh('input swipe 500 1500 500 800 400'); time.sleep(1)


def open_page():
    sh('am start -a android.intent.action.VIEW -d https://carimakanhalal.com/discover com.android.chrome')


for p in ('FINE', 'COARSE'): sh(f'pm grant com.android.chrome android.permission.ACCESS_{p}_LOCATION')
adb('emu', 'geo', 'fix', '101.7116', '3.1579')
sh('am start -a android.intent.action.VIEW -d https://carimakanhalal.com/ com.android.chrome'); time.sleep(30)
if tap('com.android.chrome:id/negative_button', 'No thanks', 'Tidak', wait=8): time.sleep(2)
if LANG == 'en': tap('EN', wait=5, begins=False); time.sleep(3)
open_page(); time.sleep(35)
shot('00-first')
if tap('com.android.chrome:id/negative_button', 'Never allow', "Don't allow", 'Jangan sekali-kali benarkan', 'Jangan benarkan', 'Block', 'Sekat', wait=8): time.sleep(3)
shot('00-answered')
tap('Is this place halal-certified?', 'Tempat ini ada sijil halal?', wait=15); time.sleep(5)
shot('00-sheet')
sh('input keyevent BACK'); time.sleep(3)

# Chrome's own settings: how the installed app is let in again (looked at only, nothing changed).
sh('am start -a android.intent.action.VIEW -d https://carimakanhalal.com/ com.android.chrome'); time.sleep(25)
shot('11-page')
tap(MENU); time.sleep(2)
scroll_to('Settings', 'Tetapan')
shot('12-menu')
tap('Settings', 'Tetapan', begins=False); time.sleep(3)
scroll_to('Site settings', 'Tetapan laman', 'Tetapan tapak')
shot('13-settings')
tap('Site settings', 'Tetapan laman', 'Tetapan tapak'); time.sleep(3)
scroll_to(*LOC)
shot('14-site-settings')
tap(*LOC); time.sleep(3)
scroll_to('carimakanhalal.com', 'https://carimakanhalal.com')
shot('15-location')
tap('carimakanhalal.com', 'https://carimakanhalal.com'); time.sleep(3)
shot('16-site')
for _ in range(5): sh('input keyevent BACK'); time.sleep(1)

# In the tab: the icon left of the address.
open_page(); time.sleep(30)
tap('Is this place halal-certified?', 'Tempat ini ada sijil halal?', wait=15); time.sleep(5)
sh('input keyevent BACK'); time.sleep(3)
shot('01-page')
tap('com.android.chrome:id/location_bar_status_icon', 'com.android.chrome:id/location_bar_status', 'com.android.chrome:id/location_bar_status_icon_view', wait=6); time.sleep(3)
shot('02-info')
tap('Permissions', 'Kebenaran', wait=4); time.sleep(3)
shot('03-permissions')
tap(*LOC, wait=4); time.sleep(3)
shot('04-location')
for _ in range(3):
    if 'page_info' in screen(): sh('input keyevent BACK'); time.sleep(2)
shot('05-back')
tap('Is this place halal-certified?', 'Tempat ini ada sijil halal?', wait=8); time.sleep(6)
for _ in range(6):
    if 'Cuba Lagi' in screen() or 'Try Again' in screen(): break
    sh('input swipe 500 1700 500 900 400'); time.sleep(1)
shot('06-retry')
tap('Cuba Lagi', 'Try Again', wait=5); time.sleep(15)
shot('07-after')
