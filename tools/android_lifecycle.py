#!/usr/bin/env python3
"""Check Back/Home, checkpoints and a debug-to-release update on a test device.

Creates a new ordinary-app journey and preserves existing save slots. Use a
selected test emulator/device; this deliberately installs both APK variants.
"""
import argparse
import hashlib
import json
import subprocess
import time
import uuid
from pathlib import Path
root=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--serial', required=True)
parser.add_argument('--debug-apk', type=Path, default=root/'build/Embervale2-demo.apk')
parser.add_argument('--release-apk', type=Path, default=root/'build/Embervale2-demo-release.apk')
args=parser.parse_args()
serial=args.serial
stamp=uuid.uuid4().hex[:8]
output=root/'build'/('android-lifecycle-'+stamp)
pkg='org.embervale.sequel'
base=['adb','-s',serial]
def adb(*args, check=True):
    return subprocess.run([*base,*args],capture_output=True,check=check,timeout=60).stdout

def activity():
    return adb('shell','cmd','package','resolve-activity','--brief',pkg).decode().splitlines()[-1].strip()
def launch():
    adb('shell','am','start','-n',activity())
    time.sleep(4)
def key(name):
    adb('shell','input','keyevent',name)
    time.sleep(.5)
def snapshot():
    settings=json.loads(adb('shell','run-as',pkg,'cat','files/settings.json'))
    slot=settings['last_slot']
    candidates=[]
    for suffix in 'ab':
        raw=adb('shell','run-as',pkg,'cat',f'files/saves/{slot}/{suffix}.json',check=False)
        try:
            envelope=json.loads(raw)
            assert hashlib.sha256(envelope['payload'].encode()).hexdigest()==envelope['sha256']
            payload=json.loads(envelope['payload'])
            candidates.append(payload)
        except (ValueError,KeyError,AssertionError): pass
    return slot, max(candidates,key=lambda value:int(value['revision']))

print('Checking lifecycle on '+serial, flush=True)
adb('wait-for-device')
adb('install','--no-incremental','-r',str(args.debug_apk))
adb('shell','am','force-stop',pkg)
launch()
time.sleep(8)
key('KEYCODE_ENTER')
time.sleep(3)
key('KEYCODE_HOME')
slot, initial=snapshot()
launch()
key('KEYCODE_BACK')
time.sleep(1)
key('KEYCODE_HOME')
_, paused=snapshot()
launch()
time.sleep(1)
key('KEYCODE_HOME')
_, paused_again=snapshot()
assert paused_again['state']['tick']==paused['state']['tick'], 'Menu must freeze clock across Home/resume'
launch()
key('KEYCODE_BACK')
time.sleep(1)
key('KEYCODE_HOME')
_, resumed=snapshot()
assert int(resumed['state']['tick'])>int(paused['state']['tick']), 'Back must resume gameplay'
adb('shell','am','force-stop',pkg)
launch()
_, after=snapshot()
assert after==resumed, 'Process restart must preserve committed checkpoint'
Path(str(output)+'-restart.png').write_bytes(adb('exec-out','screencap','-p'))
# Update the same package and signing identity from debug to release mode.
adb('install','--no-incremental','-r',str(args.release_apk))
launch()
time.sleep(6)
Path(str(output)+'-release-title.png').write_bytes(adb('exec-out','screencap','-p'))
for _ in range(4): key('KEYCODE_DPAD_DOWN')
key('KEYCODE_ENTER')
Path(str(output)+'-release-saves.png').write_bytes(adb('exec-out','screencap','-p'))
report={'serial':serial, 'package':pkg, 'slot':slot, 'initial_tick':initial['state']['tick'], 'modal_tick':paused['state']['tick'], 'after_home_modal_tick':paused_again['state']['tick'], 'resumed_tick':resumed['state']['tick'], 'process_restart_preserves_checkpoint':after==resumed, 'release_update_installed':True, 'pass':True}
output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2))
print('Evidence:', output.with_suffix('.json'))
