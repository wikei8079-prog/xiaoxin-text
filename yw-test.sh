#!/bin/bash
PKG=com.xiaoxin.youngworld; FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
tap_text(){ python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x):
 if m.group(1)==sys.argv[1] or (len(sys.argv[1])>3 and sys.argv[1] in m.group(1)):
  print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); break
PY
}
tap(){ dump; c=$(tap_text "$1"); echo "tap $1 -> $c"; if [ -n "$c" ]; then adb shell input tap $c; sleep 2; return 0; fi; return 1; }
has(){ dump; grep -q "$1" ui.xml; }
adb install -r app.apk && say install PASS || { say install FAIL; exit 1; }
adb shell pm clear $PKG; adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 6; shot 01-home
has "小新的房间" && say launch PASS || say launch FAIL
tap "换装"; shot 02-dress; has "逐件穿脱" && say dress_open PASS || say dress_open FAIL
# socks category then black socks (unowned -> try dialog -> buy)
tap "袜子"; adb shell input swipe 500 1900 500 900 400; sleep 1; tap "黑袜"; shot 03-blacksocks-try
has "试穿中" && say try_black_socks PASS || say try_black_socks FAIL
tap "购买并保留试穿"; sleep 2; has "穿戴中" && say buy_black_socks PASS || say buy_black_socks FAIL
# swim category red swim, keep black socks
adb shell input swipe 500 900 500 1900 400; sleep 1; tap "泳裤"; adb shell input swipe 500 1900 500 900 400; sleep 1; tap "红色三角泳裤"; tap "购买并保留试穿"; sleep 2; shot 04-swim
has "袜子:黑袜" && has "泳裤:红色三角泳裤" && say keep_socks_change_swim PASS || say keep_socks_change_swim FAIL
# top white tee keep swim+socks
adb shell input swipe 500 900 500 1900 400; sleep 1; tap "上衣"; adb shell input swipe 500 1900 500 900 400; sleep 1; tap "白T恤"; sleep 2; shot 05-top
has "上衣:白T恤" && has "泳裤:红色三角泳裤" && has "袜子:黑袜" && say combo_top PASS || say combo_top FAIL
# save, go home, check bubble/home then back dress cancel restores saved(entry snapshot)
tap "保存穿搭"; tap "小屋"; shot 06-home-saved; has "小新的房间" && say home_saved PASS || say home_saved FAIL
tap "换装"; tap "上衣"; tap "白T恤"; sleep 1; tap "取消试穿"; sleep 2
has "上衣:白T恤" && say cancel_restore PASS || say cancel_restore FAIL
# shop buy hoodie then back
tap "商城"; shot 07-shop; has "独立单品" && say shop_open PASS || say shop_open FAIL
adb shell input swipe 500 1800 500 700 400; sleep 1; tap "黑卫衣" || true
has "试穿中" && tap "购买并保留试穿" || true; sleep 2; shot 08-bought
adb shell input keyevent 4; sleep 2; has "逐件穿脱" && say back_to_dress PASS || say back_to_dress FAIL
# scene switch home keeps outfit (dress title check after)
tap "小屋"; tap "泳池"; shot 09-pool; tap "换装"; has "泳裤:红色三角泳裤" && say scene_keep_outfit PASS || say scene_keep_outfit FAIL
adb logcat -d > logcat.txt; grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"; exit $FAIL
