#!/bin/bash
PKG=com.wikei.khyingku
shot(){ adb shell screencap -p /sdcard/$1.png; adb pull /sdcard/$1.png $1.png >/dev/null 2>&1; adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui-$1.xml >/dev/null 2>&1; echo "SHOT $1 $(ls -l $1.png 2>/dev/null | awk '{print $5}')"; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
tap_text(){ dump; c=$(python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
ms=list(re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x))
cand=[m for m in ms if m.group(1)==sys.argv[1]] or [m for m in ms if sys.argv[1] in m.group(1)]
if cand:
 m=max(cand,key=lambda m:int(m.group(3))) if sys.argv[1] in ("首页","视频","写真","笔记","我的") else cand[0]
 print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2)
PY
); if [ -n "$c" ]; then echo "TAP $1 -> $c"; adb shell input tap $c; sleep 2; return 0; fi; echo "TAP MISS $1"; return 1; }
scroll(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/3)) 450; sleep 2; }
back(){ adb shell input keyevent 4; sleep 2; }
adb install -r app.apk || exit 1
adb shell dumpsys package $PKG | grep -E "versionCode|versionName" | head -4
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell pm grant $PKG android.permission.READ_MEDIA_IMAGES || true
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS || true
# demo photos for 写真
python3 - <<'PY'
import subprocess,os
os.makedirs('khphotos',exist_ok=True)
for i,c in enumerate(['teal','purple','orange','navy','maroon','olive'],1):
 subprocess.run(['ffmpeg','-y','-f','lavfi','-i',f'gradients=s=720x960:c0={c}:c1=white:x0=0:y0=0:x1=720:y1=960','-frames:v','1',f'khphotos/photo{i}.jpg'],capture_output=True)
PY
adb push khlib /sdcard/ >/dev/null
adb push khphotos /sdcard/khlib/photos >/dev/null 2>&1 || true
adb shell mkdir -p /sdcard/Android/data/$PKG/files
adb push library.json /sdcard/Android/data/$PKG/files/library.json >/dev/null
adb shell am start -W -n $PKG/.MainActivity --es add_path /sdcard/khlib; sleep 12
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es import_library /sdcard/Android/data/$PKG/files/library.json >/dev/null; sleep 8
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --ez seed_demo true >/dev/null; sleep 8
# dismiss Pixel Launcher ANR if present
for i in 1 2 3; do dump; if grep -q "isn't responding" ui.xml; then tap_text "Wait"; sleep 3; else break; fi; done
shot 01-home
scroll; shot 02-home-scroll
tap_text "视频"; sleep 3; shot 03-video
tap_text "写真"; sleep 3; shot 04-gallery
tap_text "笔记"; sleep 3; shot 05-notes
tap_text "我的"; sleep 3; shot 06-me
scroll; shot 07-me-tools
# X收藏入口在我的宫格
tap_text "我的"; sleep 2
if tap_text "X 收藏"; then sleep 4; shot 08-xbookmarks; back; else scroll; tap_text "X 收藏" && { sleep 4; shot 08-xbookmarks; back; }; fi
# 存储体检缓存明细
tap_text "我的"; sleep 2; scroll
if tap_text "存储体检"; then sleep 3; shot 09-storage; scroll; shot 10-cache; back; fi
# 下载列表 ⇅ 悬浮
tap_text "首页"; sleep 2
if tap_text "⇅"; then sleep 3; shot 11-downloads; back; fi
# 详情+播放器+寸止
tap_text "首页"; sleep 2
if ! tap_text "泳池边的体育生"; then read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input tap $((W/2)) $((H/3)); sleep 2; fi
sleep 4; shot 12-detail
read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input tap $((W*87/100)) $((H*635/1000)); sleep 5; shot 13-player
tap_text "寸止挑战"; sleep 2; shot 14-edge-modes

# Telegram 上传页/选片/队列/还没上传/已上传（v8.82 展览）
tap_text "我的"; sleep 2; scroll
if tap_text "Telegram"; then sleep 4; shot 15-telegram; 
  if tap_text "选择视频上传"; then sleep 4; shot 16-tg-picker; back; fi
  dump; grep -o 'text="[^"]*队列[^"]*"' ui.xml | head
  if tap_text "队列"; then sleep 3; shot 17-tg-queue;
    tap_text "还没上传"; sleep 3; shot 18-tg-pending;
    tap_text "已上传"; sleep 3; shot 19-tg-uploaded; back; fi
  back; fi
# 来源页
tap_text "视频"; sleep 3; shot 20-sources
dump; grep -o 'text="[^"]*"' ui.xml | head -40
adb logcat -d > logcat.txt; grep -c "FATAL EXCEPTION" logcat.txt || true
echo DONE
