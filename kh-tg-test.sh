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
  if tap "$1"; then adb shell input text "$2"; sleep 1; sleep 1; return 0; fi; return 1; }
scroll(){ adb shell input keyevent 93; sleep 1; adb shell input swipe 540 1500 540 900 900; sleep 1; }
tap_scroll(){ for i in 1 2 3 4 5 6; do dump; c=$(tap_text "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 1; return 0; fi; scroll; done; echo "tap miss: $1"; return 1; }

for id in $(adb shell ime list -s | tr -d "\r"); do adb shell ime disable "$id" >/dev/null 2>&1 || true; done
adb install -r app.apk || { say install FAIL; exit 1; }
say install PASS
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell mkdir -p /sdcard/Movies
for f in sample1.mp4 sample2.mp4 sample3.mp4; do [ -f "$f" ] && adb push "$f" /sdcard/Movies/ >/dev/null 2>&1; done
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Movies/sample1.mp4 >/dev/null 2>&1 || true
sleep 2
adb shell am start -W -n $PKG/.MainActivity >/dev/null; sleep 6
alive && say launch PASS || say launch FAIL
# navigate: 我的 -> Telegram (scroll/find)
adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/Movies >/dev/null; sleep 5
adb shell am force-stop $PKG; sleep 1
adb shell am start -W -n $PKG/.MainActivity --es open_tab telegram; sleep 5
dump; echo "UITEXTS $(grep -o 'text="[^"]*"' ui.xml | head -50 | tr '\n' ' ')"
for i in 1 2 3; do dump; grep -q "Telegram 直连" ui.xml && break; scroll; done
dump; grep -q "Telegram 直连" ui.xml && say tg_page PASS || say tg_page FAIL
adb shell screencap -p /sdcard/tg1.png; adb pull /sdcard/tg1.png tg1.png >/dev/null 2>&1
# fake creds + save/start (x86_64 emu: arm64 so load fails -> must show error, not crash)
type_into "api_id" "12345678" || true
type_into "api_hash" "0123456789abcdef0123456789abcdef" || true
adb shell input keyevent 4; sleep 1; dump; echo "AFTERKB $(grep -o 'text="[^"]*"' ui.xml | head -30 | tr '\n' ' ')"
type_into "手机号" "+8613800000000" || true
adb shell input keyevent 4; sleep 1
tap_scroll "保存凭据并启动" || true; sleep 4
alive && say start_no_crash PASS || say start_no_crash FAIL
dump; grep -o 'text="状态：[^"]*"' ui.xml | head -2
grep -q "TDLib 加载失败\|启动中\|待手机号\|参数被拒" ui.xml && say tdlib_state_shown PASS || say tdlib_state_shown FAIL
# fake phone + send code: the exact crash repro
tap "发验证码" || tap_scroll "发验证码" || true; sleep 5
alive && say send_code_no_crash PASS || say send_code_no_crash FAIL
dump; grep -o 'text="状态：[^"]*"' ui.xml | head -2
adb shell screencap -p /sdcard/tg2.png; adb pull /sdcard/tg2.png tg2.png >/dev/null 2>&1
# channel UI + upload entry taps must not crash when not logged in
tap_scroll "选择频道" || true; sleep 3; alive && say pick_channel_no_crash PASS || say pick_channel_no_crash FAIL
tap "取消" || true; sleep 1
tap_scroll "试传 1 部" || true; sleep 3; alive && say test_upload_no_crash PASS || say test_upload_no_crash FAIL
tap_scroll "新建 kh 频道" || true; sleep 3; alive && say create_channel_no_crash PASS || say create_channel_no_crash FAIL

# KH-TG-001 archive UI: section, batch preview, queue controls, manifest export
for i in 1 2 3 4 5 6 7 8; do dump; grep -q "云端归档" ui.xml && break; scroll; done
dump; echo "UITEXTS2 $(grep -o 'text="[^"]*"' ui.xml | head -60 | tr '\n' ' ')"
dump; grep -q "云端归档" ui.xml && say archive_section PASS || say archive_section FAIL
grep -q "安全门" ui.xml && say safety_gate PASS || say safety_gate FAIL
adb shell screencap -p /sdcard/tg3.png; adb pull /sdcard/tg3.png tg3.png >/dev/null 2>&1
tap_scroll "全部待归档" || true; sleep 3
dump; grep -q "确认归档批次\|没有待归档" ui.xml && say batch_preview PASS || say batch_preview FAIL
adb shell screencap -p /sdcard/tg4.png; adb pull /sdcard/tg4.png tg4.png >/dev/null 2>&1
tap "先不传" || adb shell input keyevent 4; sleep 1
tap_scroll "导出归档清单" || true; sleep 3; alive && say manifest_export_no_crash PASS || say manifest_export_no_crash FAIL
adb shell ls /sdcard/Download/kh影库/ 2>/dev/null | grep -q "kh-tg-manifest" && say manifest_file PASS || say manifest_file FAIL
tap_scroll "已归档" || true; sleep 2; alive && say archived_list_no_crash PASS || say archived_list_no_crash FAIL
adb shell input keyevent 4; sleep 1
# five-tab regression
for t in 首页 视频 写真 笔记 我的; do tap "$t" || true; sleep 2; alive && say "tab_$t" PASS || say "tab_$t" FAIL; done
adb logcat -d > logcat.txt 2>/dev/null
grep -q "FATAL EXCEPTION" logcat.txt && say no_fatal FAIL || say no_fatal PASS
echo "FAIL=$FAIL"
exit $FAIL
