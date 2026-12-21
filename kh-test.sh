#!/bin/bash
PKG=com.wikei.khyingku
FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
tap_text(){ python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
ms=list(re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x))
for m in ms:
 if m.group(1)==sys.argv[1]:
  print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); sys.exit()
for m in ms:
 if sys.argv[1] in m.group(1):
  print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); break
PY
}
tap(){ dump; c=$(tap_text "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 1; return 0; fi; echo "tap miss: $1"; return 1; }
wait_text(){ for i in $(seq 1 30); do dump; grep -q "$1" ui.xml && return 0; sleep 1; done; echo "wait miss: $1"; return 1; }
scroll_down(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 400; sleep 2; }
scroll_up(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input swipe $((W/2)) $((H/4)) $((W/2)) $((H*3/4)) 400; sleep 1; }

adb install -r app.apk || { say install FAIL; exit 1; }
say install PASS
adb install -r app.apk || { say install FAIL; exit 1; }; say install PASS
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell mkdir -p "/sdcard/khtest"
adb push sample1.mp4 "/sdcard/khtest/umi-pool.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/khtest/SATOSHI-socks.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/khtest/random001.mp4" >/dev/null
adb shell mv "/sdcard/khtest/umi-pool.mp4" "/sdcard/khtest/うみ体育生泳池.mp4"
adb shell mv "/sdcard/khtest/SATOSHI-socks.mp4" "/sdcard/khtest/SATOSHI白袜.mp4"
adb shell am start -W -n $PKG/.MainActivity; sleep 5; shot 01-launch
wait_text "添加视频文件夹" && say launch_empty PASS || say launch_empty FAIL
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/khtest >/dev/null
wait_text "3部" && say scan_grid PASS || say scan_grid FAIL
sleep 4; shot 02-home
for t in 分类 笔记 我的 首页; do tap "$t" || say "tab_$t" FAIL; sleep 2; dump; done
grep -q "首页" ui.xml && say tabs_cycle PASS || say tabs_cycle FAIL
# search via mascot/desc or hint if present
dump; grep -q "SATOSHI" ui.xml && say home_cards PASS || say home_cards FAIL
if tap "SATOSHI白袜"; then sleep 4; shot 03-detail; dump
  grep -qi "SATOSHI" ui.xml && say detail_open PASS || say detail_open FAIL
  adb shell input keyevent 4; sleep 2
else say detail_open FAIL; fi
# restart persistence (DB v6)
adb shell am force-stop $PKG; sleep 1; adb shell am start -n $PKG/.MainActivity >/dev/null; sleep 5
wait_text "3部" && say restart_persist PASS || say restart_persist FAIL
adb logcat -d > logcat.txt
grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"; exit $FAIL
