#!/bin/bash
PKG=com.xiaoxin.youngworld; FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
tap_text(){ python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x):
 if sys.argv[1] in m.group(1):
  print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); break
PY
}
tap(){ c=$(tap_text "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 2; return 0; fi; return 1; }
adb install -r app.apk && say install PASS || { say install FAIL; exit 1; }
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 6; shot 01-home; dump
grep -q "小屋" ui.xml && say launch PASS || say launch FAIL
tap "换装"; shot 02-dress; dump; grep -q "恢复初始泳裤" ui.xml && say dress_open PASS || say dress_open FAIL
tap "居家白T黑短裤"; dump; grep -q "穿戴中" ui.xml && say dress_swap PASS || say dress_swap FAIL
tap "篮球服"; shot 03-shop; dump; grep -q "返回换装" ui.xml && say shop_from_dress PASS || say shop_from_dress FAIL
tap "返回换装"; shot 04-back-dress; dump; grep -q "恢复初始泳裤" ui.xml && say shop_back PASS || say shop_back FAIL
tap "商城"; dump; tap "篮球服"; sleep 2; dump; grep -q "买下" ui.xml && say buy_dialog PASS || say buy_dialog FAIL
tap "买"; shot 05-bought; dump; grep -q "穿戴中" ui.xml && say buy_wear PASS || say buy_wear FAIL
adb shell input keyevent 4; sleep 2; dump; grep -q "恢复初始泳裤" ui.xml && say system_back PASS || say system_back FAIL
tap "陪伴"; dump; grep -q "摸摸头" ui.xml && say companion PASS || say companion FAIL
tap "我的"; shot 06-mine; dump; grep -q "陪伴日记" ui.xml && say mine PASS || say mine FAIL
adb logcat -d > logcat.txt 2>/dev/null; grep -q "FATAL EXCEPTION.*youngworld" logcat.txt && say no_crash FAIL || say no_crash PASS
exit $FAIL
