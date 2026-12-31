"""Install the site from Chrome on the emulator. Usage: run.py <ms|en>"""
import json, os, re, subprocess, sys, time, urllib.request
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


# As ios/head.py, for Chrome: move the web manifest and the app's tags from the page's <body> to its <head>, as the next version sends them.
MOVE = """document.head.append(...document.body.querySelectorAll('title, link[rel="manifest"], link[rel="icon"], link[rel="apple-touch-icon"], meta[name="mobile-web-app-capable"], meta[name^="apple-mobile-web-app-"]'))"""


def fix_head(port=9222):
    import websocket
    pages = json.load(urllib.request.urlopen(f'http://127.0.0.1:{port}/json/list'))
    page = next(p for p in pages if p['type'] == 'page' and 'carimakanhalal.com' in p['url'])
    ws = websocket.create_connection(page['webSocketDebuggerUrl'], suppress_origin=True, timeout=30)
    def call(n, method, **params):
        ws.send(json.dumps({'id': n, 'method': method, 'params': params}))
        while True:
            m = json.loads(ws.recv())
            if m.get('id') == n: return m
    call(1, 'Runtime.evaluate', expression=MOVE); time.sleep(5)
    print('manifest', str(call(2, 'Page.getAppManifest'))[:300])
    print('in the way of installing:', call(3, 'Page.getInstallabilityErrors'))
    ws.close()


adb('root'); time.sleep(3); adb('wait-for-device')
sh(f'setprop persist.sys.locale {"ms-MY" if LANG == "ms" else "en-US"}')
sh(f'settings put system system_locales {"ms-MY" if LANG == "ms" else "en-US"}')  # phones with the Play Store give no root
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
adb('forward', 'tcp:9222', 'localabstract:chrome_devtools_remote')
fix_head()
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
open(f'{OUT}/webapk.txt', 'w').write(sh('pm list packages | grep -i webapk; dumpsys package com.android.vending | grep versionName; dumpsys shortcut | grep -i -A3 carimakan | head -20'))
sh('input keyevent HOME'); shot('06-home')
sh('input swipe 950 1000 150 1000 250'); shot('07-home-2')
tap('CariMakanHalal', wait=8)
time.sleep(15)
shot('08-app')
