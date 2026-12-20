#!/bin/bash
PKG=com.wikei.khyingku
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
taptext(){ dump; c=$(python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
ms=list(re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x))
exact=[m for m in ms if m.group(1)==sys.argv[1]]
m=(max(exact,key=lambda m:int(m.group(3))) if sys.argv[1] in ('首页','分类','笔记','管理','我的') else exact[0]) if exact else None
if m: print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2)
PY
); [ -n "$c" ] && adb shell input tap $c; sleep 2; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; echo "RESULT shot_$1 done"; }
adb install -r app.apk && echo "RESULT install PASS" || echo "RESULT install FAIL"
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell am start -n $PKG/.MainActivity >/dev/null; sleep 5
dump; grep -q "小新搜索" ui.xml && echo "RESULT mascot PASS" || echo "RESULT mascot FAIL"
shot shot-home
taptext "我的"; shot shot-me
taptext "笔记"; taptext "● 记录此刻"; sleep 1; shot shot-record
dump; grep -q "记录此刻" ui.xml && echo "RESULT record_sheet PASS" || echo "RESULT record_sheet FAIL"
adb shell pidof $PKG >/dev/null && echo "RESULT no_crash PASS" || echo "RESULT no_crash FAIL"
