#!/usr/bin/env python3
"""Configure the installed Godot editor for this machine's Android toolchain."""
import os
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SDK = Path(os.environ.get('ANDROID_SDK_ROOT', '/opt/homebrew/share/android-commandlinetools'))
JAVA = Path(os.environ.get('JAVA_HOME', '/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home'))
SETTINGS = Path.home() / 'Library/Application Support/Godot/editor_settings-4.7.tres'
ADB = Path('/opt/homebrew/bin/adb').resolve().parent

if not (SDK / 'platform-tools/adb').exists():
    (SDK / 'platform-tools').symlink_to(ADB, target_is_directory=True)
key = ROOT / 'build/tooling/debug.keystore'
if not key.exists():
    subprocess.run([
        str(JAVA / 'bin/keytool'), '-genkeypair', '-keystore', str(key),
        '-storepass', 'android', '-alias', 'androiddebugkey', '-keypass', 'android',
        '-keyalg', 'RSA', '-validity', '10000', '-dname', 'CN=Embervale Development',
    ], check=True, capture_output=True)
if not SETTINGS.exists():
    raise SystemExit('Run python3 tools/run.py import before configuring the editor.')
text = SETTINGS.read_text()
values = {
    'export/android/android_sdk_path': str(SDK),
    'export/android/java_sdk_path': str(JAVA),
    'export/android/debug_keystore': str(key),
    'export/android/debug_keystore_user': 'androiddebugkey',
    'export/android/debug_keystore_pass': 'android',
}
for name, value in values.items():
    line = f'{name} = "{value}"'
    pattern = rf'^{re.escape(name)} = .*?$'
    if re.search(pattern, text, flags=re.M):
        text = re.sub(pattern, line, text, flags=re.M)
    else:
        text += line + '\n'
SETTINGS.write_text(text)
print('Configured Android SDK, JDK 17 and the local development keystore.')
