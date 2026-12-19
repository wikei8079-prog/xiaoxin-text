#!/bin/bash
PKG=com.xiaoxin.youngworld; FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
find_xy(){ python3 - "$1" "$2" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x):
 ok = m.group(1)==sys.argv[1] if sys.argv[2]=='exact' else sys.argv[1] in m.group(1)
 if ok:
  print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); break
PY
}
tap(){ c=$(find_xy "$1" sub); if [ -n "$c" ]; then adb shell input tap $c; sleep 2; return 0; fi; return 1; }
tap_exact(){ c=$(find_xy "$1" exact); if [ -n "$c" ]; then adb shell input tap $c; sleep 2; return 0; fi; return 1; }
adb install -r app.apk && say install PASS || { say install FAIL; exit 1; }
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 6; shot 01-home; dump
grep -q "小屋" ui.xml && say launch PASS || say launch FAIL
tap_exact "换装"; shot 02-dress; dump; grep -q "恢复初始泳裤" ui.xml && say dress_open PASS || say dress_open FAIL
adb shell input swipe 540 1700 540 800 300; sleep 2; dump; tap "居家白T黑短裤"; dump; tap_exact "穿上"; sleep 1
adb shell input swipe 540 800 540 1700 300; sleep 2; dump; grep -q "居家白T黑短裤" ui.xml && say dress_swap PASS || say dress_swap FAIL
tap_exact "运动袜子"; dump; tap "篮球服"; dump; tap_exact "去商城购买"; shot 03-shop; dump
grep -q "返回换装" ui.xml && say shop_from_dress PASS || say shop_from_dress FAIL
tap "返回换装"; shot 04-back-dress; dump; grep -q "恢复初始泳裤" ui.xml && say shop_back PASS || say shop_back FAIL
tap_exact "商城"; adb shell input swipe 540 1700 540 500 300; sleep 1; adb shell input swipe 540 1700 540 900 300; sleep 2; dump; tap "篮球服"; sleep 2; dump; grep -q "购买并穿上" ui.xml && say detail PASS || say detail FAIL
tap_exact "购买并穿上"; sleep 2; dump; grep -q "买下" ui.xml && say buy_dialog PASS || say buy_dialog FAIL
tap_exact "买"; shot 05-bought; dump; grep -q "穿戴中" ui.xml && say buy_wear PASS || say buy_wear FAIL
adb shell input keyevent 4; sleep 2; dump; grep -q "恢复初始泳裤" ui.xml && say system_back PASS || say system_back FAIL
tap_exact "陪伴"; dump; grep -q "摸摸头" ui.xml && say companion PASS || say companion FAIL
tap_exact "我的"; shot 06-mine; dump; grep -q "陪伴日记" ui.xml && say mine PASS || say mine FAIL
adb logcat -d > logcat.txt 2>/dev/null; grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
exit $FAIL
