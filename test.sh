#!/bin/bash
PKG=com.wikei.khyingku
which ffmpeg >/dev/null || (sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null 2>&1)
ffmpeg -y -f lavfi -i testsrc=duration=30:size=640x360:rate=15 -f lavfi -i sine=frequency=440:duration=30 -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest sample1.mp4 >/dev/null 2>&1
ffmpeg -y -f lavfi -i smptebars=duration=30:size=640x360:rate=15 -f lavfi -i sine=frequency=660:duration=30 -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest sample2.mp4 >/dev/null 2>&1
ffmpeg -y -f lavfi -i color=c=teal:duration=30:size=640x360:rate=15 -f lavfi -i sine=frequency=550:duration=30 -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest sample3.mp4 >/dev/null 2>&1
ffmpeg -y -f lavfi -i color=c=orange:size=640x800 -frames:v 1 photo1.jpg >/dev/null 2>&1
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
coords(){ dump; python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
ms=list(re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x))
exact=[m for m in ms if m.group(1)==sys.argv[1]]
m=(max(exact,key=lambda m:int(m.group(3))) if sys.argv[1] in ('首页','分类','笔记','我的') else exact[0]) if exact else None
if m: print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2)
PY
}
taptext(){ c=$(coords "$1"); [ -n "$c" ] && adb shell input tap $c; sleep 2; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; echo "RESULT shot_$1 done"; }
adb install -r app.apk && echo "RESULT install PASS" || echo "RESULT install FAIL"
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell pm grant $PKG android.permission.READ_MEDIA_IMAGES || true
adb shell rm -rf /sdcard/khtest; adb shell mkdir -p "/sdcard/khtest/jipin/sub" "/sdcard/khtest/zhilnan" /sdcard/khtest/other
adb push sample1.mp4 "/sdcard/khtest/jipin/movie1.mp4" >/dev/null
adb push sample1.mp4 "/sdcard/khtest/jipin/sub/movie2.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/khtest/zhilnan/movie3.mp4" >/dev/null
adb push sample3.mp4 /sdcard/khtest/other/keep.mp4 >/dev/null
adb push photo1.jpg /sdcard/khtest/jipin/photo1.jpg >/dev/null
adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/khtest >/dev/null; sleep 6
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --ez seed_demo true >/dev/null; sleep 8
shot 01-home
taptext "分类"; sleep 2; shot 02-category
c=$(coords "隐私"); [ -n "$c" ] && adb shell input swipe $c $c 1000; sleep 2; shot 03-privacy-sheet
adb shell input keyevent 4; sleep 1
taptext "笔记"; sleep 2; shot 04-notes
taptext "我的"; sleep 2; shot 05-me
taptext "首页"; sleep 2; taptext "▶ 播放"; sleep 3; shot 06-player
adb shell input keyevent 4; sleep 1; dump
adb logcat -d > logcat.txt
adb shell pidof $PKG >/dev/null && echo "RESULT no_crash PASS" || echo "RESULT no_crash FAIL"
ls -lh *.png
