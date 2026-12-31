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
sh("echo 'chrome --disable-fre --no-default-browser-check --no-first-run --disable-features=Translate,TranslateUI' > /data/local/tmp/chrome-command-line; am set-debug-app --persistent com.android.chrome")
open(f'{OUT}/versions.txt', 'w').write(sh('dumpsys package com.android.chrome | grep versionName; getprop ro.build.version.release; getprop persist.sys.locale; wm size; wm density'))

LOC = ('Location', 'Lokasi')
MENU = 'com.android.chrome:id/menu_button'


def scroll_to(*words, turns=6):
    for _ in range(turns):
        x = screen()
        if any(f'"{w}"' in x for w in words): return
        sh('input swipe 500 1500 500 800 400'); time.sleep(1)


def open_page(path='discover', wait=35):
    """In the same tab each time, so Chrome has nothing to say about many tabs."""
    sh(f'am start -a android.intent.action.VIEW -d https://carimakanhalal.com/{path} --es com.android.browser.application_id com.android.chrome com.android.chrome')
    time.sleep(wait)


VERIFY = ('Is this place halal-certified?', 'Tempat ini ada sijil halal?')
RETRY = ('Cuba Lagi', 'Try Again')


def to_retry():
    tap(*VERIFY, wait=20); time.sleep(6)
    for _ in range(7): sh('input swipe 500 2000 500 1300 300'); time.sleep(1)  # to the end, where the button is


for p in ('FINE', 'COARSE'): sh(f'pm grant com.android.chrome android.permission.ACCESS_{p}_LOCATION')
adb('emu', 'geo', 'fix', '101.7116', '3.1579')
open_page('')
if tap('com.android.chrome:id/negative_button', 'No thanks', 'Tidak', wait=8): time.sleep(2)
if LANG == 'en': tap('EN', wait=5, begins=False); time.sleep(3)
open_page()
tap('Never allow', 'Jangan sekali-kali benarkan', wait=15); time.sleep(3)
shot('00-first')
for _ in range(4):
    if not any(w in screen() for w in ('Data dan Sumber', 'Data and Sources')): break
    sh('input tap 540 850'); time.sleep(4)  # beside the sheet: closes it
shot('00-closed')

# Chrome's own settings: how the installed app is let in again (looked at only, nothing changed yet).
tap(MENU); time.sleep(2)
scroll_to('Settings', 'Tetapan')
shot('12-menu')
tap('Settings', 'Tetapan', begins=False); time.sleep(3)
scroll_to('Site settings', 'Tetapan tapak')
shot('13-settings')
tap('Site settings', 'Tetapan tapak'); time.sleep(3)
scroll_to(*LOC)
shot('14-site-settings')
tap(*LOC); time.sleep(3)
shot('15-location')
tap('https://carimakanhalal.com', 'carimakanhalal.com'); time.sleep(3)
shot('16-site')
tap('Edit', begins=False); time.sleep(3)
shot('17-edit')
tap('Allow', 'Benarkan', begins=False); time.sleep(2)  # chosen, not confirmed
shot('18-allowed')
sh('am force-stop com.android.chrome'); time.sleep(4)

# In the tab: the icon left of the address.
open_page(wait=45)
to_retry()
shot('06-retry')
tap(*RETRY, wait=2)  # only for its place: the page loads again, still blocked
open_page(wait=45)
shot('01-page')
tap('com.android.chrome:id/location_bar_status_icon', 'com.android.chrome:id/location_bar_status', wait=8); time.sleep(3)
shot('02-info')
tap('Permissions', 'Kebenaran', *LOC, wait=4); time.sleep(3)
shot('03-permissions')
if not tap('android:id/switch_widget', 'com.android.chrome:id/switchWidget', *LOC, wait=4): print('no switch')
time.sleep(3)
shot('04-location')
open_page(wait=45)
shot('07-after')
