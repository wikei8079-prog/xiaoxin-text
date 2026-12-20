#!/bin/bash
# kh影库 v7.3 emulator tap-through: group ops, quick classify, search,
# history fold, orient icons, silent share, telegram scaffold, refresh log.
PKG=com.wikei.khyingku
FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
coords(){ python3 - "$1" <<'PYEOF'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
nodes=[]
for m in re.finditer(r'<node[^>]*>',x):
 tag=m.group(0)
 def attr(n):
  mm=re.search(n+r'="([^"]*)"',tag); return mm.group(1) if mm else ""
 b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',tag)
 if not b: continue
 import os
 H=int(os.environ.get('KH_H','2400'))
 if (int(b.group(2))+int(b.group(4)))//2>H-170 or int(b.group(4))<0: continue
 nodes.append((attr('text'),attr('content-desc'),[int(b.group(i)) for i in range(1,5)]))
q=sys.argv[1]
exact=[n for n in nodes if n[0]==q or n[1]==q]
pool=exact or [n for n in nodes if q in n[0] or q in n[1]]
if pool:
 n=max(pool,key=lambda n:n[2][1]) if q in ('首页','分类','笔记','我的') else pool[0]
 print((n[2][0]+n[2][2])//2,(n[2][1]+n[2][3])//2)
PYEOF
}
texts(){ dump; python3 - <<'PYEOF'
import re
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
ts=[t for t in re.findall(r'text="([^"]+)"',x)]
print("UITEXTS "+" | ".join(ts[:40]))
PYEOF
}
scroll_tap(){ for i in 1 2 3 4 5 6 7 8; do tap "$1" && return 0; scroll_down; done; texts; return 1; }
tap(){ dump; c=$(coords "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 1; return 0; fi; echo "tap miss: $1"; return 1; }
longpress(){ dump; c=$(coords "$1"); if [ -n "$c" ]; then adb shell input swipe $c $c 900; sleep 1; return 0; fi; echo "lp miss: $1"; return 1; }
wait_text(){ for i in $(seq 1 25); do dump; grep -q "$1" ui.xml && return 0; sleep 1; done; echo "wait miss: $1"; return 1; }
scroll_down(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 350; sleep 1; }
scroll_up(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input swipe $((W/2)) $((H/4)) $((W/2)) $((H*3/4)) 350; sleep 1; }
exists(){ adb shell "[ -e '$1' ] && echo yes || echo no" | tr -d '\r'; }
T0=$(date +%s)
export KH_H=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1 | cut -dx -f2 | tr -d '\r')
echo "SCREEN_H $KH_H"

adb install -r app.apk || { say install FAIL; exit 1; }
say install PASS
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell appops set --uid $PKG MANAGE_EXTERNAL_STORAGE allow || true
adb shell appops set $PKG android:manage_external_storage allow || true
adb shell am start -W -n $PKG/.MainActivity >/dev/null; sleep 3; adb shell am force-stop $PKG; sleep 1
adb shell mkdir -p "/sdcard/Android/data/com.wikei.khyingku/files/体育生组" "/sdcard/Android/data/com.wikei.khyingku/files/奶狗组"
adb push sample1.mp4 "/sdcard/Android/data/com.wikei.khyingku/files/体育生组/a1.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/Android/data/com.wikei.khyingku/files/体育生组/a2.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/Android/data/com.wikei.khyingku/files/奶狗组/b1.mp4" >/dev/null
adb push sample1.mp4 "/sdcard/Android/data/com.wikei.khyingku/files/random001.mp4" >/dev/null
# exact duplicates for dupe screening (same content, different name/folder)
adb push sample2.mp4 "/sdcard/Android/data/com.wikei.khyingku/files/奶狗组/a2copy.mp4" >/dev/null

adb shell am start -W -n $PKG/.MainActivity >/dev/null; sleep 4
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/Android/data/com.wikei.khyingku/files >/dev/null
if wait_text "今日神作"; then say scan_home PASS; else say scan_home FAIL; adb shell ls -R /sdcard/Android/data/com.wikei.khyingku/files; exit 1; fi
sleep 3; shot 01-home
adb logcat -d | grep -q "KHREFRESH" && say high_refresh_request PASS || say high_refresh_request FAIL
dump; grep -q "小新搜索" ui.xml && say mascot_home PASS || say mascot_home FAIL

# --- search: mascot dialog, search, back home ---
tap "小新搜索"; sleep 1
if wait_text "搜什么"; then say search_dialog PASS; else say search_dialog FAIL; fi
shot 02-search
tap "比如"; sleep 1
adb shell input text a1; sleep 1
tap "搜索 ›"; sleep 2; dump
grep -q "筛选结果" ui.xml && grep -q "回首页" ui.xml && say search_results_backbar PASS || say search_results_backbar FAIL
shot 03-search-results
tap "回首页"; sleep 2; dump
grep -q "今日神作" ui.xml && say search_back_home PASS || say search_back_home FAIL

# --- category: group long-press rename (USB sync) ---
tap "分类"; sleep 2; shot 04-cat
wait_text "好东西" && say cat_tiles PASS || say cat_tiles FAIL
longpress "体育生组"; sleep 1
if wait_text "重命名分组"; then say group_longpress_menu PASS; else say group_longpress_menu FAIL; fi
shot 05-group-menu
tap "重命名分组"; sleep 1
tap "新分组名" || tap "体育生组"; sleep 1
adb shell input keyevent 123; adb shell input text X; sleep 1
tap "改名"; sleep 5; tap "知道了" || true; dump; adb shell ls -R /sdcard/Android/data/com.wikei.khyingku/files
grep -q "体育生组X" ui.xml && say group_rename_ui PASS || say group_rename_ui FAIL
[ "$(exists '/sdcard/Android/data/com.wikei.khyingku/files/体育生组X/a1.mp4')" = yes ] && say group_rename_usb PASS || { say group_rename_usb FAIL; adb shell ls -R /sdcard/Android/data/com.wikei.khyingku/files; }

# --- group delete: videos back to root/未分类 ---
scroll_down; texts; longpress "奶狗组" || { scroll_up; longpress "奶狗组"; }; sleep 1
tap "删除分组（视频回未分类）"; sleep 1
if wait_text "删除分组「奶狗组」"; then say group_delete_confirm PASS; else say group_delete_confirm FAIL; fi
tap "删除分组"; sleep 5; tap "知道了" || true; adb shell ls -R /sdcard/Android/data/com.wikei.khyingku/files
[ "$(exists '/sdcard/Android/data/com.wikei.khyingku/files/b1.mp4')" = yes ] && say group_delete_usb_root PASS || { say group_delete_usb_root FAIL; adb shell ls -R /sdcard/Android/data/com.wikei.khyingku/files; }
dump; grep -q "奶狗组" ui.xml && say group_delete_ui FAIL || say group_delete_ui PASS

# --- move group to subgroup picker exists ---
scroll_up; longpress "体育生组X" || { scroll_down; longpress "体育生组X"; }; sleep 1
tap "移到其他分组下（变子分组）"; sleep 1; dump
grep -q "移到哪里" ui.xml && say group_move_picker PASS || say group_move_picker FAIL
adb shell input keyevent 4; sleep 1

# --- quick classify by existing groups + naming ---
tap "我的"; sleep 2; scroll_down; scroll_down
tap "快速整理未分类"; sleep 2; dump
grep -q "从哪个分组开始" ui.xml && grep -q "全部待整理" ui.xml && say sort_chooser_groups PASS || say sort_chooser_groups FAIL
shot 06-sort-chooser
tap "全部待整理"; sleep 2; dump
grep -q "快速整理" ui.xml && grep -q "自动起名" ui.xml && say sort_naming_field PASS || say sort_naming_field FAIL
shot 07-sort
tap "自动起名"; sleep 1; scroll_down; scroll_down
tap "保存，下一部"; sleep 2; scroll_up; scroll_up; dump
grep -q "2 /" ui.xml && say sort_next PASS || say sort_next FAIL
adb shell input keyevent 4; sleep 1

# --- long-press single video = quick edit ---
tap "分类"; sleep 2
tap "体育生组X"; sleep 2; shot 08-group-page
dump; grep -q "全部" ui.xml && say group_page PASS || say group_page FAIL
texts; longpress "a1"; sleep 2; dump; texts
grep -q "编辑这部" ui.xml && say longpress_quickedit PASS || say longpress_quickedit FAIL
shot 09-quickedit
adb shell input keyevent 4; sleep 1; dump
grep -q "体育生组X" ui.xml && say quickedit_back_realtime PASS || say quickedit_back_realtime FAIL

# --- detail orient icons + player ---
tap "体育生组X"; sleep 2; texts; tap "体育生组X·体育生·001" || tap "a2"; sleep 3; dump; texts; scroll_down; dump; texts
grep -q "竖屏" ui.xml && grep -q "横屏" ui.xml && say detail_orient_icons PASS || say detail_orient_icons FAIL
shot 10-detail
scroll_up; tap "expand_fullscreen" || tap "横屏"; sleep 3; dump; texts
grep -q "1.0x\|撸点\|记录此刻" ui.xml && say player_modern PASS || say player_modern FAIL
shot 11-player
adb shell input keyevent 4; sleep 2
adb shell input keyevent 4; sleep 2

# --- history 3-day foldable ---
tap "我的"; sleep 2
scroll_tap "历史记录"; sleep 2; dump; texts
grep -q "今天" ui.xml && grep -q "昨天" ui.xml && grep -q "前天" ui.xml && say history_3day PASS || say history_3day FAIL
shot 12-history
tap "今天"; sleep 1; dump
grep -q "展开" ui.xml && say history_fold PASS || say history_fold FAIL
tap "今天"; sleep 1
adb shell input keyevent 4; sleep 1

# --- dupes page fast ---
scroll_down
scroll_tap "重复片清理"
sleep 3; dump
grep -q "重复筛选" ui.xml && say dupes_page PASS || say dupes_page FAIL
shot 13-dupes
adb shell input keyevent 4; sleep 1

# --- telegram scaffold ---
tap "我的"; sleep 2; scroll_tap "Telegram 云影库" || tap "私密频道"
sleep 2; dump
grep -q "等待 api_id" ui.xml && say tg_waiting_api PASS || say tg_waiting_api FAIL
shot 14-telegram
scroll_down; scroll_down; scroll_down; dump
scroll_tap "生成队列"
sleep 2; dump
grep -q "上传队列" ui.xml && say tg_queue PASS || say tg_queue FAIL
tap "暂停"; sleep 1; dump
grep -q "继续" ui.xml && say tg_pause_resume PASS || say tg_pause_resume FAIL
adb shell input keyevent 4; sleep 1

# --- silent share ---
adb shell am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT 'https://x.com/kei/status/123' -n $PKG/.ShareActivity >/dev/null
sleep 2
TOP=$(adb shell dumpsys activity activities | grep -m1 "topResumedActivity" || true)
echo "SHARE_TOP $TOP"
echo "$TOP" | grep -q "ShareActivity" && say share_silent FAIL || say share_silent PASS
adb shell am start -n $PKG/.MainActivity >/dev/null; sleep 3
tap "我的"; sleep 2; scroll_down; scroll_down; scroll_down; dump
tap "待下载" || tap "我的下载"; sleep 1

echo "ELAPSED $(( $(date +%s) - T0 ))s"
adb logcat -d > logcat.txt
grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"
exit $FAIL
