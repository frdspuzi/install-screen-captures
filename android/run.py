"""Install the site from Chrome on the emulator. Usage: run.py <ms|en>"""
import os, re, subprocess, sys, time
import xml.etree.ElementTree as ET
LANG, OUT = sys.argv[1], '/tmp/shots'
os.makedirs(OUT, exist_ok=True)


def adb(*a, raw=False):
    r = subprocess.run(['adb', *a], capture_output=True, timeout=120).stdout
    return r if raw else r.decode(errors='replace')


def sh(c): return adb('shell', c)


def screen():
    sh('uiautomator dump /sdcard/u.xml')
    x = sh('cat /sdcard/u.xml')
    return x[x.find('<?xml'):]


def shot(name):
    time.sleep(2)
    open(f'{OUT}/{name}.png', 'wb').write(adb('exec-out', 'screencap', '-p', raw=True))
    open(f'{OUT}/{name}.xml', 'w').write(screen())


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
sh('am start -a android.intent.action.VIEW -d https://carimakanhalal.com/ com.android.chrome')
time.sleep(30)
shot('00-first')
if tap('com.android.chrome:id/negative_button', 'No thanks', 'Tidak', wait=3): time.sleep(2)
if LANG == 'en': tap('EN', wait=5, begins=False); time.sleep(3)
shot('01-page')
tap('com.android.chrome:id/menu_button')
shot('02-menu')
if not tap('Install and create shortcut', 'Pasang dan buat pintasan', 'Install app', 'Pasang apl', 'Add to Home screen', 'Tambahkan kepada Skrin utama', 'Tambah ke skrin utama', 'Tambahkan pada', wait=4):
    sh('input swipe 700 1800 700 700 300'); shot('02b-menu')
    tap('Install and create shortcut', 'Pasang dan buat pintasan', 'Install app', 'Pasang apl', 'Add to Home screen', 'Tambah')
shot('03-choice')
tap('Install', 'Pasang', wait=6)
shot('04-install')
tap('com.android.chrome:id/positive_button', 'com.android.chrome:id/button_install', 'Install', 'Pasang', wait=5)
shot('04b-dialog')
tap('Add to home screen', 'Tambahkan pada skrin utama', wait=10)
time.sleep(25)
shot('05-after')
sh('input keyevent HOME'); shot('06-home')
if not tap('CariMakanHalal', wait=5):
    sh('input swipe 700 2200 700 600 300'); shot('07-drawer'); tap('CariMakanHalal', wait=8)
time.sleep(15)
shot('08-app')
