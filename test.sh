#!/bin/bash
# Eco emulator tap-through: webpage / download-confirm / room dress-up
PKG=com.lopez.musefloating
FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
tap_text(){ python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x):
 if m.group(1)==sys.argv[1]:
  print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); break
PY
}
tap(){ c=$(tap_text "$1"); if [ -n "$c" ]; then adb shell input tap $c; return 0; fi; return 1; }
wait_text(){ for i in $(seq 1 15); do dump; grep -q "$1" ui.xml && return 0; sleep 2; done; return 1; }

adb install -r app.apk || { say install FAIL; exit 1; }
say install PASS
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 15; shot 01-launch
adb shell pidof $PKG >/dev/null && say launch PASS || say launch FAIL

# webpage link open (same session via VIEW intent to activity)
adb shell am start -a android.intent.action.VIEW -d https://example.com -n $PKG/.MainActivity >/dev/null
sleep 10; shot 02-webpage
adb shell pidof $PKG >/dev/null && say webpage PASS || say webpage FAIL

# download confirm dialog
adb shell am start -a android.intent.action.VIEW -d https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf -n $PKG/.MainActivity >/dev/null
if wait_text "下载文件"; then shot 03-download-confirm; say download_confirm PASS; tap "下载"; sleep 8; shot 04-downloaded
 adb shell ls /sdcard/Download/ | grep -qi dummy && say download_file PASS || say download_file FAIL
else shot 03-download-confirm; say download_confirm FAIL; say download_file FAIL; fi

# room: long-press companion top-right (132dp, top74 right10)
read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' ')
D=$(adb shell wm density | grep -o '[0-9]*' | tail -1); D=${D:-420}
X=$((W - 76*D/160)); Y=$((140*D/160))
echo "screen ${W}x${H} density $D longpress $X $Y"
adb shell input swipe $X $Y $X $Y 1000
if wait_text "保存装扮"; then shot 05-room; say room_open PASS
 dump; tap "清晨卧室" || adb shell input tap $((W*42/100)) $((H*84/100)); sleep 2; shot 06-outfit-swap; dump; grep -Eq "换好啦|这套喜欢吗|新造型" ui.xml && say outfit_swap PASS || say outfit_swap FAIL
 dump; if tap "保存装扮"; then sleep 2; shot 07-outfit-save; say outfit_save PASS; else say outfit_save FAIL; fi
 adb shell input keyevent 4; sleep 2
else shot 05-room; say room_open FAIL; say outfit_swap FAIL; say outfit_save FAIL; fi

# muse.ai/files mock (unauth emulator): confirm dialog or HTTP toast
# proves Gecko navigation + onExternalResponse, not silent failure
adb shell am start -a android.intent.action.VIEW -d https://muse.ai/files/1390927364113525/1762238658941248/ah55hxgrehk1xg57z68ep9c2/__.apk -n $PKG/.MainActivity >/dev/null
sleep 12; shot 08-muse-mock; dump
if grep -q "下载文件" ui.xml; then say muse_mock PASS; tap "取消"; sleep 2
else adb logcat -d > /tmp/lc.txt; grep -Eq "muse file|external response" /tmp/lc.txt && say muse_mock PASS || say muse_mock FAIL; fi

adb logcat -d > logcat.txt
grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"
exit $FAIL
