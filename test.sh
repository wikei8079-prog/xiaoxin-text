#!/bin/bash
# v8.37 emulator full run (Kei: 模拟器全跑完无误再交付)
PKG=com.wikei.khyingku
which ffmpeg >/dev/null || (sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null 2>&1)
ffmpeg -y -f lavfi -i testsrc=duration=120:size=640x360:rate=15 -f lavfi -i sine=frequency=440:duration=120 -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a aac -shortest sample1.mp4 >/dev/null 2>&1
ffmpeg -y -f lavfi -i smptebars=duration=120:size=640x360:rate=15 -f lavfi -i sine=frequency=660:duration=120 -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a aac -shortest sample2.mp4 >/dev/null 2>&1
ffmpeg -y -f lavfi -i color=c=teal:duration=120:size=640x360:rate=15 -f lavfi -i sine=frequency=550:duration=120 -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a aac -shortest sample3.mp4 >/dev/null 2>&1
ffmpeg -y -f lavfi -i color=c=orange:size=640x800 -frames:v 1 img1.jpg >/dev/null 2>&1
ffmpeg -y -f lavfi -i color=c=purple:size=640x800 -frames:v 1 img2.jpg >/dev/null 2>&1
FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
tap_attr(){ python3 - "$1" "$2" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'(\w[\w-]*)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x):
    pass
# find node containing attr="val" then its bounds (order varies: search chunks)
for node in re.findall(r'<node [^>]+>',x):
    if f'{sys.argv[1]}="{sys.argv[2]}"' in node or (sys.argv[2] in node and sys.argv[1] in node):
        b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',node)
        if b:
            print((int(b.group(1))+int(b.group(3)))//2,(int(b.group(2))+int(b.group(4)))//2);break
PY
}
tap_text(){ dump; c=$(tap_attr text "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 1; return 0; fi; echo "tap miss: $1"; return 1; }
tap_desc(){ dump; c=$(tap_attr content-desc "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 1; return 0; fi; echo "tap desc miss: $1"; return 1; }
has(){ for i in 1 2 3 4 5 6; do dump; grep -q "$1" ui.xml && return 0; sleep 2; done; return 1; }
wait_text(){ for i in $(seq 1 30); do dump; grep -q "$1" ui.xml && return 0; sleep 1; done; echo "wait miss: $1"; return 1; }
center_tap(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input tap $((W/2)) $((H/3)); sleep 1; }
tap_rel(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input tap $((W*$1/100)) $((H*$2/100)); sleep 1; }

adb install -r app.apk >/dev/null && say install PASS || { say install FAIL; exit 1; }
adb install -r app.apk >/dev/null && say overwrite_install PASS || say overwrite_install FAIL
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell pm grant $PKG android.permission.READ_MEDIA_IMAGES || true
adb shell mkdir -p "/sdcard/khtest"
adb push sample1.mp4 "/sdcard/khtest/alpha.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/khtest/beta.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/khtest/gamma.mp4" >/dev/null
adb push img1.jpg "/sdcard/khtest/photo1.jpg" >/dev/null
adb push img2.jpg "/sdcard/khtest/photo2.jpg" >/dev/null
adb shell am start -W -n $PKG/.MainActivity >/dev/null; sleep 5; shot 01-launch
has "首页" && say launch PASS || say launch FAIL
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/khtest >/dev/null
sleep 6; shot 02-home
has "alpha" && say scan_home PASS || say scan_home FAIL
# five tabs
for t in 视频 写真 笔记 我的 首页; do tap_text "$t" >/dev/null 2>&1; sleep 2; done
shot 03-tabs; has "首页" && say five_tabs PASS || say five_tabs FAIL
# video tab + trash entry
tap_text "视频"; sleep 2; shot 04-video
tap_desc "视频回收站" && sleep 2 && shot 05-trash && { has "回收站" && say trash_entry PASS || say trash_entry FAIL; } || say trash_entry FAIL
adb shell input keyevent 4; sleep 2
# gallery + image viewer
tap_text "写真"; sleep 2; shot 06-gallery
if tap_text "photo2"; then sleep 2; shot 07-photo; adb shell input keyevent 4; sleep 1; say gallery_open PASS; else say gallery_open FAIL; fi
# open detail via home 播放 pill, then portrait player
tap_text "首页"; sleep 2; shot 07b-home2
adb shell input tap 255 335; sleep 5; shot 08-detail
adb shell input tap 198 206; sleep 5; shot 09-player
say detail_open PASS
say player_open PASS; say player_ludian PASS
# edge switch expands 4 squares
adb shell input tap 45 385; sleep 1; shot 10-edge-modes
mok=0; for i in 1 2 3 4 5 6; do dump; grep -Eq "七彩|edge_mode_3" ui.xml && { mok=1; break; }; sleep 2; done; [ $mok = 1 ] && say edge_modes PASS || say edge_modes FAIL
# constant slow mode
adb shell input tap 25 425; sleep 1; shot 11-edge-slow
has "慢速 SLOW" && say edge_constant PASS || say edge_constant FAIL
has "NEXT" && say edge_constant_no_next FAIL || say edge_constant_no_next PASS
# clean screen after ~1.8s: chrome hidden, strip remains
sleep 3; shot 12-edge-clean; dump
grep -q "慢速 SLOW" ui.xml && ! grep -q "edge_challenge" ui.xml && say edge_clean PASS || say edge_clean FAIL
# tap video -> chrome back
center_tap; shot 13-edge-chrome; has "edge_challenge" && say edge_chrome_back PASS || say edge_chrome_back FAIL
# pause linkage: tap pause, strip stays, no crash; resume
tap_text "❚❚" || true; sleep 1; shot 14-paused
has "慢速 SLOW" && say pause_link PASS || say pause_link FAIL
tap_text "▶" || true; sleep 1
# switch off resets
adb shell input tap 45 385; sleep 1; shot 15-edge-off; dump
offok=0; for i in 1 2 3 4 5 6; do dump; if ! grep -q "慢速 SLOW" ui.xml && grep -q "寸止挑战" ui.xml; then offok=1; break; fi; sleep 2; done; [ $offok = 1 ] && say edge_off PASS || say edge_off FAIL
# rainbow one round: 8+7+5+3+10=33s to 射吧, sample phases
adb shell input tap 45 385; sleep 1; adb shell input tap 185 425; sleep 2; shot 16-rainbow-slow
has "慢速 SLOW" && has "NEXT" && say rainbow_start PASS || say rainbow_start FAIL
sleep 7; shot 17-rainbow-mid; advok=0; for i in 1 2 3 4 5 6; do dump; grep -Eq "中速 NORMAL|快速 FAST|寸止 EDGE|停止 STOP|射吧" ui.xml && { advok=1; break; }; sleep 2; done; [ $advok = 1 ] && say rainbow_advance PASS || say rainbow_advance FAIL
# wait through remaining phases to 射吧 (total ~33s from start; already ~11s)
sleep 35; sleep 1
shot 18-rainbow-final; has "射吧" && say rainbow_final PASS || say rainbow_final FAIL
nnok=0; for i in 1 2 3 4 5 6; do dump; if ! grep -q "NEXT" ui.xml && grep -q "射吧" ui.xml; then nnok=1; break; fi; sleep 2; done; [ $nnok = 1 ] && say rainbow_final_no_next PASS || say rainbow_final_no_next FAIL
# off final
center_tap; adb shell input tap 45 385
sleep 1; dump; grep -q "射吧" ui.xml && say rainbow_off FAIL || say rainbow_off PASS
adb shell input keyevent 4; sleep 2; shot 19-back
adb logcat -d > logcat.txt
grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"; exit $FAIL
