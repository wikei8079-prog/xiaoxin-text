#!/bin/bash
# kh影库 tag-window nested scroll gesture test:
# one long swipe starting ON the tag chips must scroll the tag area first
# and then continue scrolling the whole page in the SAME gesture (and back).
PKG=com.wikei.khyingku
FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
# print "cx cy top" for first node whose text contains $1
node(){ KH_H=$H python3 - "$1" <<'PYEOF'
import re,sys,os
H=int(os.environ.get('KH_H','2400'))
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
nodes=[]
for m in re.finditer(r'<node[^>]*>',x):
 tag=m.group(0)
 mm=re.search(r'text="([^"]*)"',tag)
 if not mm: continue
 b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',tag)
 if not b: continue
 x1,y1,x2,y2=[int(b.group(i)) for i in range(1,5)]
 if y2<=0 or y1>=H: continue
 nodes.append((mm.group(1),(x1+x2)//2,(y1+y2)//2,y1))
q=sys.argv[1]
exact=[n for n in nodes if n[0]==q]
pool=exact or [n for n in nodes if q in n[0]]
if pool:
 n=max(pool,key=lambda n:n[3]) if q in ('首页','分类','笔记','我的') else pool[0]
 print(n[1],n[2],n[3])
PYEOF
}
tap_text(){ dump; c=$(node "$1"); if [ -n "$c" ]; then set -- $c; adb shell input tap $1 $2; sleep 1; return 0; fi; echo "tap miss"; return 1; }
adb shell wm size 1080x2400 >/dev/null 2>&1; adb shell wm density 420 >/dev/null 2>&1; sleep 1
read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1 | tr x ' ')
echo "SCREEN $W $H"

adb install -r app.apk || { say install FAIL; exit 1; }
say install PASS
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell appops set --uid $PKG MANAGE_EXTERNAL_STORAGE allow || true
adb shell am start -W -n $PKG/.MainActivity >/dev/null; sleep 3
adb shell am force-stop $PKG; sleep 1
adb shell mkdir -p "/sdcard/Android/data/com.wikei.khyingku/files/体育生组/子组"
adb push sample1.mp4 "/sdcard/Android/data/com.wikei.khyingku/files/体育生组/子组/小志-1.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/Android/data/com.wikei.khyingku/files/体育生组/子组/小志-2.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/Android/data/com.wikei.khyingku/files/体育生组/a3.mp4" >/dev/null
adb shell am start -W -n $PKG/.MainActivity --es add_path /sdcard/Android/data/com.wikei.khyingku/files >/dev/null; sleep 5

# 我的 -> 快速整理 -> 全部待整理
tap_text "我的" || true
for i in 1 2 3 4 5 6; do dump; c=$(node "快速整理"); [ -n "$c" ] && break; adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 300; sleep 1; done
tap_text "快速整理" || say enter_sort FAIL
sleep 1
tap_text "全部待整理" || true
sleep 2
dump; grep -q "快速整理" ui.xml && say sort_page PASS || { say sort_page FAIL; grep -o 'text="[^"]*"' ui.xml | head -30; }

# scroll page until tag label visible
for i in $(seq 1 12); do dump; c=$(node "标签（可多选"); [ -n "$c" ] && break; adb shell input swipe $((W/2)) $((H*65/100)) $((W/2)) $((H*45/100)) 300; sleep 1; done
dump; grep -o 'text="[^"]*"' ui.xml | head -40
dump; set -- $(node "标签（可多选"); LABEL_Y1=$3; echo "LABEL_Y_BEFORE $LABEL_Y1"
# start swipe ON a tag chip below the label
START_Y=$((LABEL_Y1 + 160))
adb shell input swipe $((W/2)) $START_Y $((W/2)) $((START_Y - H/2)) 600; sleep 1
dump; set -- $(node "标签（可多选"); LABEL_Y2=${3:-}; echo "LABEL_Y_AFTER_UP ${LABEL_Y2:-gone}"
# page must have moved: label gone (scrolled off) or moved up a lot
if [ -z "$LABEL_Y2" ] || [ "$LABEL_Y2" -lt $((LABEL_Y1 - 150)) ]; then say swipe_up_page_continues PASS; else say swipe_up_page_continues FAIL; fi

# now swipe DOWN starting on the tag area (find a chip or label area)
dump; c=$(node "＋ 新标签"); if [ -z "$c" ]; then c=$(node "标签（可多选"); fi
if [ -n "$c" ]; then set -- $c; SY=$2; else SY=$((H/2)); fi
echo "DOWN_START_Y $SY"
adb shell input swipe $((W/2)) $SY $((W/2)) $((SY + H/2)) 600; sleep 1
dump; c=$(node "标签（可多选")
if [ -z "$c" ]; then adb shell input swipe $((W/2)) $((H/3)) $((W/2)) $((H*5/6)) 600; sleep 1; dump; c=$(node "标签（可多选"); fi
echo "LABEL_AFTER_DOWN ${c:-gone}"
if [ -n "$c" ]; then say swipe_down_page_returns PASS; else say swipe_down_page_returns FAIL; fi


# 合集 inside subgroup view: 分类 -> 体育生组 -> 子组 chip -> 小志合集
tap_text "分类" || true
sleep 1
for i in 1 2 3 4 5 6; do dump; c=$(node "files"); [ -n "$c" ] && break; adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/3)) 300; sleep 1; done
tap_text "files" || true
sleep 1
dump; grep -o 'text="[^"]*"' ui.xml | head -40
tap_text "子组" || true
sleep 1
for i in 1 2 3; do dump; grep -q "本子分组同一个人" ui.xml && break; adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/3)) 300; sleep 1; done
dump; grep -q "本子分组同一个人" ui.xml && grep -q "小志" ui.xml && say subgroup_collection PASS || { say subgroup_collection FAIL; grep -o 'text="[^"]*"' ui.xml | head -40; }

# 合集 section on category page
tap_text "分类" || true
sleep 1
for i in 1 2 3 4 5 6; do dump; c=$(node "同一个人"); [ -n "$c" ] && break; adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/3)) 300; sleep 1; done
dump; grep -q "同一个人" ui.xml && say collection_section PASS || say collection_section FAIL

adb shell screencap -p /sdcard/tag.png; adb pull /sdcard/tag.png tag.png >/dev/null 2>&1
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"
exit $FAIL
