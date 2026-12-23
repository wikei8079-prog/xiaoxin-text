#!/bin/bash
PKG=com.wikei.khyingku
FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
alive(){ [ -n "$(adb shell pidof $PKG | tr -d '\r')" ]; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
tap_text(){ python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x):
 if sys.argv[1] in m.group(1):
  print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); break
PY
}
tap(){ dump; c=$(tap_text "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 1; return 0; fi; echo "tap miss: $1"; return 1; }
type_into(){ # hint text value
  if tap "$1"; then adb shell input text "$2"; sleep 1; adb shell input keyevent 111; sleep 1; return 0; fi; return 1; }
scroll(){ adb shell input swipe 540 1600 540 450 800; sleep 2; }

adb install -r app.apk || { say install FAIL; exit 1; }
say install PASS
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell am start -W -n $PKG/.MainActivity >/dev/null; sleep 6
alive && say launch PASS || say launch FAIL
# navigate: 我的 -> Telegram (scroll/find)
dump; echo "UITEXTS $(grep -o 'text="[^"]*"' ui.xml | head -40 | tr '\n' ' ')"
tap "我的" || adb shell input tap 950 2280; sleep 2
dump; echo "UITEXTS $(grep -o 'text="[^"]*"' ui.xml | head -60 | tr '\n' ' ')"
for i in 1 2 3 4 5 6 7 8; do dump; grep -q 'text="Telegram"' ui.xml && break; scroll; dump; echo "UITEXTS $(grep -o 'text="[^"]*"' ui.xml | tail -30 | tr '\n' ' ')"; done
tap "Telegram" || true; sleep 3
dump; echo "UITEXTS $(grep -o 'text="[^"]*"' ui.xml | head -40 | tr '\n' ' ')"
for i in 1 2 3; do dump; grep -q "Telegram 直连" ui.xml && break; scroll; done
dump; grep -q "Telegram 直连" ui.xml && say tg_page PASS || say tg_page FAIL
adb shell screencap -p /sdcard/tg1.png; adb pull /sdcard/tg1.png tg1.png >/dev/null 2>&1
# fake creds + save/start (x86_64 emu: arm64 so load fails -> must show error, not crash)
type_into "api_id" "12345678" || true
type_into "api_hash" "0123456789abcdef0123456789abcdef" || true
tap "保存凭据并启动" || true; sleep 4
alive && say start_no_crash PASS || say start_no_crash FAIL
dump; grep -o 'text="状态：[^"]*"' ui.xml | head -2
grep -q "TDLib 加载失败\|启动中\|待手机号\|参数被拒" ui.xml && say tdlib_state_shown PASS || say tdlib_state_shown FAIL
# fake phone + send code: the exact crash repro
type_into "手机号" "+8613800000000" || true
tap "发验证码" || true; sleep 5
alive && say send_code_no_crash PASS || say send_code_no_crash FAIL
dump; grep -o 'text="状态：[^"]*"' ui.xml | head -2
adb shell screencap -p /sdcard/tg2.png; adb pull /sdcard/tg2.png tg2.png >/dev/null 2>&1
# channel UI + upload entry taps must not crash when not logged in
tap "选择频道" || true; sleep 3; alive && say pick_channel_no_crash PASS || say pick_channel_no_crash FAIL
adb shell input keyevent 4; sleep 1
tap "试传" || true; sleep 3; alive && say test_upload_no_crash PASS || say test_upload_no_crash FAIL
adb shell input keyevent 4; sleep 1
tap "新建 kh 频道" || true; sleep 3; alive && say create_channel_no_crash PASS || say create_channel_no_crash FAIL
adb logcat -d > logcat.txt 2>/dev/null
grep -q "FATAL EXCEPTION" logcat.txt && say no_fatal FAIL || say no_fatal PASS
echo "FAIL=$FAIL"
exit $FAIL
