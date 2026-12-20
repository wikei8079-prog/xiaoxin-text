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
adb shell rm -rf /sdcard/khtest; adb shell mkdir -p "/sdcard/khtest/极品/子" "/sdcard/khtest/直男" /sdcard/khtest/other
adb push sample1.mp4 "/sdcard/khtest/极品/movie1.mp4" >/dev/null
adb push sample1.mp4 "/sdcard/khtest/极品/子/movie2.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/khtest/直男/movie3.mp4" >/dev/null
adb push sample3.mp4 /sdcard/khtest/other/keep.mp4 >/dev/null
echo decoy | adb shell "cat > /sdcard/khtest/other/notes.txt"
ffmpeg -y -f lavfi -i testsrc=duration=30:size=360x640:rate=15 -f lavfi -i sine=frequency=440:duration=30 -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest portrait.mp4 >/dev/null 2>&1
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
dump; grep -q "极品" ui.xml && echo "RESULT folder_group PASS" || echo "RESULT folder_group FAIL"
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es move_first_to "直男" >/dev/null; sleep 5
adb shell ls -R /sdcard/khtest
[ "$(adb shell '[ -f "/sdcard/khtest/直男/movie1.mp4" ] && echo yes' | tr -d '\r')" = yes ] && echo "RESULT group_move_file PASS" || echo "RESULT group_move_file FAIL"
[ "$(adb shell '[ -f /sdcard/khtest/other/keep.mp4 ] && [ -f /sdcard/khtest/other/notes.txt ] && echo yes' | tr -d '\r')" = yes ] && echo "RESULT decoys_untouched PASS" || echo "RESULT decoys_untouched FAIL"
adb shell pidof $PKG >/dev/null && echo "RESULT no_crash PASS" || echo "RESULT no_crash FAIL"
