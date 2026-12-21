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
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell mkdir -p "/sdcard/khtest/sub"
adb push sample1.mp4 "/sdcard/khtest/umi-pool.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/khtest/SATOSHI-socks.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/khtest/random001.mp4" >/dev/null
# rename sample1 via folder structure test is covered by keyword in name below
adb shell mv "/sdcard/khtest/umi-pool.mp4" "/sdcard/khtest/うみ体育生泳池.mp4"
adb shell mv "/sdcard/khtest/SATOSHI-socks.mp4" "/sdcard/khtest/SATOSHI白袜.mp4"

adb shell am start -W -n $PKG/.MainActivity
sleep 5; shot 01-launch
echo "PIDOF $(adb shell pidof $PKG)"
adb shell dumpsys activity activities | grep -m3 -i "khyingku\|topResumed"
adb logcat -d | grep -i "khyingku" | tail -20
if wait_text "添加视频文件夹"; then say launch_empty PASS; else say launch_empty FAIL; adb logcat -d | grep -A5 "FATAL\|AndroidRuntime" | tail -30; exit 1; fi

adb shell am force-stop $PKG; sleep 1; adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/khtest >/dev/null
if wait_text "うみ体育生泳池"; then say scan_grid PASS; else say scan_grid FAIL; adb logcat -d | grep -i "KHSCAN\|FATAL" | tail -20; adb shell ls -la /sdcard/khtest; exit 1; fi
sleep 6; shot 02-grid
dump; grep -q "神作\|体育生" ui.xml && say autoclassify_chip PASS || say autoclassify_chip FAIL

# play + seek
if tap "うみ体育生泳池"; then
  if wait_text "全屏"; then say player_open PASS; else say player_open FAIL; fi
  sleep 3; tap "+10"; sleep 1; shot 03-player-seek; dump
  python3 -c "import re,sys; m=re.search(r'text=\"0:(\d\d) /',open('ui.xml',encoding='utf-8',errors='ignore').read()); sys.exit(0 if m and int(m.group(1))>=10 else 1)" && say seek PASS || say seek FAIL
  tap "1.0x"; sleep 2; dump; grep -q "1.25x" ui.xml || { tap "1.0x"; sleep 2; dump; }
  grep -q "1.25x" ui.xml && say speed PASS || say speed FAIL
  adb shell input keyevent 4; sleep 2
else say player_open FAIL; say seek FAIL; say speed FAIL; fi
wait_text "为你推荐" && say back_home PASS || say back_home FAIL

# search
read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' ')
D=$(adb shell wm density | grep -o '[0-9]*' | tail -1); D=${D:-420}
tap "搜索标题、模特、标签"; sleep 1
adb shell input text SATOSHI; sleep 2; shot 04-search; dump
grep -q "共 1 部" ui.xml && say search PASS || say search FAIL
adb shell input keyevent 4; sleep 1
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 5

# fast sort unmatched
tap "喜欢"
if wait_text "未分类(1)"; then say unmatched_inbox PASS; else say unmatched_inbox FAIL; fi
shot 05-like
tap "开始快速整理"
if wait_text "1 / 1"; then say sort_open PASS; else say sort_open FAIL; fi
sleep 3; shot 06-sort
tap "极品"; tap "神作"; tap "体育生"
tap "保存，下一部" || { scroll_down; tap "保存，下一部"; }
wait_text "整理完成" && say sort_done PASS || say sort_done FAIL

# restart persistence
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 5
tap "喜欢"; shot 07-persist; dump
grep -q "极品(1)" ui.xml && say persist_group PASS || say persist_group FAIL
grep -q "未分类" ui.xml && say persist_unmatched_gone FAIL || say persist_unmatched_gone PASS

tap "我的"; shot 08-me; scroll_down; dump
grep -q "自动分类规则" ui.xml && say rules_entry PASS || say rules_entry FAIL
scroll_down; dump
grep -q "导入 Telegram 影库" ui.xml && say telegram_import_entry PASS || say telegram_import_entry FAIL

# telegram library import + dedupe + source filter
adb shell mkdir -p /sdcard/Android/data/$PKG/files
adb push library.json /sdcard/Android/data/$PKG/files/library.json >/dev/null
adb shell am force-stop $PKG; sleep 1; adb shell am start -n $PKG/.MainActivity --es import_library /sdcard/Android/data/$PKG/files/library.json >/dev/null
if wait_text "共 4 部"; then say tg_import_dedupe PASS; else say tg_import_dedupe FAIL; adb logcat -d | grep KHIMPORT | tail -2; adb shell ls -la /sdcard/Android/data/$PKG/files/; fi
shot 09-tg-wall
tap "Telegram"; sleep 2; dump
grep -q "TG独有样本" ui.xml && ! grep -q "random001" ui.xml && say tg_filter PASS || say tg_filter FAIL
tap "全部来源"; sleep 2

# offline hide: unplug simulation
adb shell mv /sdcard/khtest /sdcard/khtest_off
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 5
shot 10-offline; dump
grep -q "共 2 部" ui.xml && grep -q "TG独有样本" ui.xml && ! grep -q "random001" ui.xml && say offline_hide PASS || say offline_hide FAIL
tap "我的"
for i in 1 2 3 4; do dump; grep -q "显示未插入U盘的片" ui.xml && break; scroll_down; done
tap "显示未插入U盘的片"; sleep 2; dump; grep -q "开（灰色显示）" ui.xml && say offline_toggle_on PASS || say offline_toggle_on FAIL
tap "首页"; sleep 2; shot 10b-toggle; dump
grep -o '共 [0-9]* 部' ui.xml | head -1
grep -q "共 4 部" ui.xml && say offline_toggle PASS || say offline_toggle FAIL
adb shell mv /sdcard/khtest_off /sdcard/khtest

tap "分类"; shot 11-cat; dump
grep -q "全部标签" ui.xml && say categories PASS || say categories FAIL


# ---- large library: 1200 entries, pagination/search/tabs/sort-resume ----
tap "首页"; sleep 1
python3 - <<'PYEOF'
import json
arr=[{"title":f"BigSort{i:04d}","tags":[],"link":f"https://t.me/c/999/{i}"} for i in range(1,1201)]
open("big-library.json","w").write(json.dumps(arr))
PYEOF
adb push big-library.json /sdcard/Android/data/$PKG/files/big-library.json >/dev/null
adb shell am force-stop $PKG; sleep 1; adb shell am start -n $PKG/.MainActivity --es import_library /sdcard/Android/data/$PKG/files/big-library.json >/dev/null
if wait_text "共 1204 部"; then say large_import PASS; else say large_import FAIL; fi
dump
python3 -c "import sys; x=open('ui.xml',encoding='utf-8',errors='ignore').read(); n=x.count('BigSort'); print('first_page_cards~',n); sys.exit(0 if 0<n<=60 else 1)" && say large_first_page PASS || say large_first_page FAIL
scroll_down; scroll_down; scroll_down; dump
grep -q "BigSort" ui.xml && say large_paginate PASS || say large_paginate FAIL
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 5
tap "搜索标题、模特、标签"; sleep 1
adb shell input text BigSort1199; sleep 2; dump
grep -q "共 1 部" ui.xml && say large_search PASS || say large_search FAIL
adb shell input keyevent 4; sleep 1
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 5

# tab switching x3 with 1204 entries
TABOK=1; T0=$(date +%s)
for i in 1 2 3; do
  tap "喜欢" || TABOK=0; dump; grep -q "我的喜欢" ui.xml || TABOK=0
  tap "分类" || TABOK=0; dump; grep -q "全部标签" ui.xml || TABOK=0
  tap "我的" || TABOK=0; dump; grep -q "添加视频文件夹" ui.xml || TABOK=0
  tap "首页" || TABOK=0; dump; grep -q "为你推荐" ui.xml || TABOK=0
done
echo "TAB_SWITCH_12_TAPS_SECONDS $(( $(date +%s) - T0 ))"
[ $TABOK = 1 ] && say tab_switch_large PASS || say tab_switch_large FAIL

# quick-sort progress persistence (group-only choice must leave inbox)
tap "喜欢"
if wait_text "未分类(1200)"; then say large_inbox PASS; else say large_inbox FAIL; fi
tap "开始快速整理"
if wait_text "1 / 1200"; then say sort_start PASS; else say sort_start FAIL; fi
for i in 2 3 4; do
  tap "极品"; scroll_down; tap "保存，下一部"
  sleep 1
done
scroll_up; scroll_up; dump; grep -q "4 / 1200" ui.xml && say sort_progress PASS || say sort_progress FAIL
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 5
tap "喜欢"; dump
grep -q "未分类(1197)" ui.xml && say sort_inbox_updated PASS || say sort_inbox_updated FAIL
for i in 1 2 3 4 5 6; do dump; grep -q "极品(4)" ui.xml && break; scroll_down; done
dump; grep -q "极品(4)" ui.xml && say sort_group_updated PASS || say sort_group_updated FAIL
scroll_up; scroll_up; scroll_up; scroll_up; scroll_up; scroll_up
tap "开始快速整理"; sleep 2; dump
grep -q "4 / 1200" ui.xml && say sort_resume PASS || say sort_resume FAIL
scroll_down; tap "撤销上一步"; sleep 1; scroll_up; scroll_up; dump
grep -q "3 / 1200" ui.xml && say sort_undo PASS || say sort_undo FAIL
tap "极品"; scroll_down; tap "保存，下一部"; sleep 1; scroll_up; scroll_up; dump
grep -q "4 / 1200" ui.xml && say sort_redo_save PASS || say sort_redo_save FAIL

# player still opens with large library
tap "首页"; sleep 1
tap "搜索标题、模特、标签"; sleep 1
adb shell input text SATOSHI; sleep 2
adb shell input keyevent 4; sleep 1
if tap "SATOSHI白袜"; then
  if wait_text "全屏"; then say player_large PASS; else say player_large FAIL; fi
  adb shell input keyevent 4; sleep 2
else say player_large FAIL; fi

adb logcat -d > logcat.txt
grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"
exit $FAIL
