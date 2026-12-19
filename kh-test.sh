#!/bin/bash
PKG=com.wikei.khyingku
FAIL=0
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
tap(){ dump; c=$(tap_text "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 2; return 0; fi; echo "tap miss: $1"; return 1; }
wait_text(){ for i in $(seq 1 20); do dump; grep -q "$1" ui.xml && return 0; sleep 2; done; echo "wait miss: $1"; return 1; }

adb install -r app.apk || { say install FAIL; exit 1; }
say install PASS
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell mkdir -p "/sdcard/khtest/sub"
adb push sample1.mp4 "/sdcard/khtest/umi-pool.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/khtest/SATOSHI-socks.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/khtest/random001.mp4" >/dev/null
# rename sample1 via folder structure test is covered by keyword in name below
adb shell mv "/sdcard/khtest/umi-pool.mp4" "/sdcard/khtest/うみ体育生泳池.mp4"
adb shell mv "/sdcard/khtest/SATOSHI-socks.mp4" "/sdcard/khtest/SATOSHI白袜.mp4"

adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 5; shot 01-launch
wait_text "添加视频文件夹" && say launch_empty PASS || say launch_empty FAIL

adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/khtest >/dev/null
if wait_text "共 3 部"; then say scan_grid PASS; else say scan_grid FAIL; fi
sleep 6; shot 02-grid
dump; grep -q "神作\|体育生" ui.xml && say autoclassify_chip PASS || say autoclassify_chip FAIL

# play + seek
if tap "うみ体育生泳池"; then
  if wait_text "全屏"; then say player_open PASS; else say player_open FAIL; fi
  sleep 3; tap "+10s"; sleep 2; shot 03-player-seek; dump
  grep -Eq 'text="0:1[0-9] / 0:30"' ui.xml && say seek PASS || say seek FAIL
  tap "1.0x"; dump; grep -q "1.25x" ui.xml && say speed PASS || say speed FAIL
  adb shell input keyevent 4; sleep 2
else say player_open FAIL; say seek FAIL; say speed FAIL; fi
wait_text "为你推荐" && say back_home PASS || say back_home FAIL

# search
read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' ')
D=$(adb shell wm density | grep -o '[0-9]*' | tail -1); D=${D:-420}
adb shell input tap $((W/2)) $((118*D/160)); sleep 1
adb shell input text SATOSHI; sleep 2; shot 04-search; dump
grep -q "SATOSHI白袜" ui.xml && ! grep -q "random001" ui.xml && say search PASS || say search FAIL
adb shell input keyevent 4; sleep 1
adb shell am force-stop $PKG; sleep 1
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 5

# fast sort unmatched
tap "喜欢"
if wait_text "未分类(1)"; then say unmatched_inbox PASS; else say unmatched_inbox FAIL; fi
shot 05-like
tap "开始快速整理"
if wait_text "1 / 1"; then say sort_open PASS; else say sort_open FAIL; fi
sleep 3; shot 06-sort
tap "极品"; tap "神作"; tap "体育生"
tap "保存，下一部"
wait_text "整理完成" && say sort_done PASS || say sort_done FAIL

# restart persistence
adb shell am force-stop $PKG; sleep 1
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 5
tap "喜欢"; shot 07-persist; dump
grep -q "极品(1)" ui.xml && say persist_group PASS || say persist_group FAIL
grep -q "未分类" ui.xml && say persist_unmatched_gone FAIL || say persist_unmatched_gone PASS

tap "我的"; shot 08-me; dump
grep -q "Telegram 私密频道 k h · 待接入" ui.xml && say telegram_status PASS || say telegram_status FAIL
grep -q "自动分类规则" ui.xml && say rules_entry PASS || say rules_entry FAIL

tap "分类"; shot 09-cat; dump
grep -q "全部标签" ui.xml && say categories PASS || say categories FAIL

adb logcat -d > logcat.txt
grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"
exit $FAIL
