#!/bin/bash
PKG=com.wikei.khyingku
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui-$1.xml >/dev/null 2>&1; echo "SHOT $1 $(ls -l $1.png 2>/dev/null | awk '{print $5}')"; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
tap_text(){ dump; c=$(python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
ms=list(re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x))
cand=[m for m in ms if m.group(1)==sys.argv[1]] or [m for m in ms if sys.argv[1] in m.group(1)]
if cand:
 m=max(cand,key=lambda m:int(m.group(3))) if sys.argv[1] in ("首页","分类","笔记","我的") else cand[0]
 print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2)
PY
); if [ -n "$c" ]; then echo "TAP $1 -> $c"; adb shell input tap $c; sleep 2; return 0; fi; echo "TAP MISS $1"; return 1; }
scroll(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/3)) 450; sleep 2; }
back(){ adb shell input keyevent 4; sleep 2; }

adb install -r app.apk || exit 1
adb shell dumpsys package $PKG | grep -E "versionCode|versionName" | head -4
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS || true
adb push khlib /sdcard/ >/dev/null
adb shell mkdir -p /sdcard/Android/data/$PKG/files
adb push library.json /sdcard/Android/data/$PKG/files/library.json >/dev/null
adb shell am start -W -n $PKG/.MainActivity --es add_path /sdcard/khlib
sleep 12
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es import_library /sdcard/Android/data/$PKG/files/library.json >/dev/null
sleep 8
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --ez seed_demo true >/dev/null
sleep 8
shot 01-home
tap_text "分类"; sleep 3; shot 02-category
tap_text "好东西"; sleep 3; shot 03-good
back
tap_text "笔记"; sleep 3; shot 04-notes
tap_text "我的"; sleep 3; shot 05-me
scroll; shot 06-me-tools
tap_text "Telegram"; sleep 3; shot 07-telegram
back
tap_text "首页"; sleep 3
# detail: tap a known title if present, else tap hero area
if ! tap_text "球场边的加油声"; then
  if ! tap_text "泳池边的体育生"; then read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input tap $((W/2)) $((H/3)); sleep 2; fi
fi
sleep 4; shot 08-detail
read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input tap $((W*87/100)) $((H*635/1000)); sleep 5; shot 09-player; back; sleep 2; adb shell input keyevent 4; sleep 1
back
tap_text "我的"; sleep 2; scroll
if tap_text "快速工具"; then sleep 3; shot 10-tools; back; fi
tap_text "我的"; sleep 2
if tap_text "快速整理"; then sleep 3; shot 11-quick-sort; back; back; fi
adb logcat -d > logcat.txt
grep -c "FATAL EXCEPTION" logcat.txt || true
echo DONE
