#!/bin/bash
PKG=com.wikei.khyingku
which ffmpeg >/dev/null || (sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null 2>&1)
ffmpeg -y -f lavfi -i testsrc=duration=30:size=640x360:rate=15 -f lavfi -i sine=frequency=440:duration=30 -c:v libx264 -b:v 2000k -minrate 2000k -maxrate 2000k -bufsize 4000k -pix_fmt yuv420p -c:a aac -shortest sample1.mp4 >/dev/null 2>&1
ffmpeg -y -f lavfi -i smptebars=duration=30:size=640x360:rate=15 -f lavfi -i sine=frequency=660:duration=30 -c:v libx264 -b:v 2000k -minrate 2000k -maxrate 2000k -bufsize 4000k -pix_fmt yuv420p -c:a aac -shortest sample2.mp4 >/dev/null 2>&1
ffmpeg -y -f lavfi -i color=c=teal:duration=30:size=640x360:rate=15 -f lavfi -i sine=frequency=550:duration=30 -c:v libx264 -b:v 2000k -minrate 2000k -maxrate 2000k -bufsize 4000k -pix_fmt yuv420p -c:a aac -shortest sample3.mp4 >/dev/null 2>&1
ls -lh sample*.mp4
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
adb shell rm -rf /sdcard/khtest; adb shell mkdir -p "/sdcard/khtest/jipin/sub" "/sdcard/khtest/zhilnan" /sdcard/khtest/other
adb push sample1.mp4 "/sdcard/khtest/jipin/movie1.mp4" >/dev/null
adb push sample1.mp4 "/sdcard/khtest/jipin/sub/movie2.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/khtest/zhilnan/movie3.mp4" >/dev/null
adb push sample3.mp4 /sdcard/khtest/other/keep.mp4 >/dev/null
echo decoy | adb shell "cat > /sdcard/khtest/other/notes.txt"
ffmpeg -y -i sample1.mp4 -vf scale=360:640 -c:a copy portrait.mp4 >/dev/null 2>&1
adb push portrait.mp4 /sdcard/khtest/portrait.mp4 >/dev/null
adb shell "printf x > /sdcard/khtest/html.mp4"
ls -lh sample1.mp4 portrait.mp4
adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/khtest >/dev/null; sleep 6
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --ez seed_demo true >/dev/null; sleep 5
dump; grep -q "小新搜索" ui.xml && echo "RESULT mascot PASS" || echo "RESULT mascot FAIL"
#shot shot-home
taptext "我的"; #shot shot-me
taptext "笔记"; #shot shot-notes
dump; grep -q "回忆" ui.xml && echo "RESULT memory_card PASS" || echo "RESULT memory_card FAIL"
grep -q "最近观看" ui.xml && echo "RESULT recent_removed FAIL" || echo "RESULT recent_removed PASS"
taptext "● 记录此刻"; sleep 1; #shot shot-record
dump; grep -q "今天看过的" ui.xml && echo "RESULT today_list PASS" || echo "RESULT today_list FAIL"
grep -q "出来这部" ui.xml && echo "RESULT finish_select PASS" || echo "RESULT finish_select FAIL"
grep -q "今日最喜欢" ui.xml && echo "RESULT fav_select PASS" || echo "RESULT fav_select FAIL"
adb shell input keyevent 4; sleep 1
taptext "首页"; sleep 2; taptext "portrait"; sleep 3; #shot shot-detail-portrait
adb logcat -d | grep KHASPECT | tail -2
adb shell input keyevent 4; sleep 1
taptext "管理"; sleep 1; taptext "快速重复筛选"; sleep 3; #shot shot-dupes
dump; grep -q "相似度" ui.xml && echo "RESULT dupe_similarity PASS" || echo "RESULT dupe_similarity FAIL"
grep -q "html" ui.xml && echo "RESULT tiny_excluded FAIL" || echo "RESULT tiny_excluded PASS"
taptext "分类"; sleep 2; #shot shot-groups
dump; grep -o 'text="[^"]*"' ui.xml | head -40; grep -q "jipin" ui.xml && echo "RESULT folder_group PASS" || echo "RESULT folder_group FAIL"
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es move_first_to "zhilnan" >/dev/null; sleep 5
adb shell ls -R /sdcard/khtest; adb logcat -d | grep -E "KHGROUP|KHSCAN" | tail -5
[ "$(adb shell '[ -f "/sdcard/khtest/zhilnan/movie1.mp4" ] && echo yes' | tr -d '\r')" = yes ] && echo "RESULT group_move_file PASS" || echo "RESULT group_move_file FAIL"
[ "$(adb shell '[ -f /sdcard/khtest/other/keep.mp4 ] && [ -f /sdcard/khtest/other/notes.txt ] && echo yes' | tr -d '\r')" = yes ] && echo "RESULT decoys_untouched PASS" || echo "RESULT decoys_untouched FAIL"
adb shell pidof $PKG >/dev/null && echo "RESULT no_crash PASS" || echo "RESULT no_crash FAIL"
