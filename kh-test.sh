#!/bin/bash
PKG=com.wikei.khyingku
FAIL=0
say(){ echo "RESULT $1 $2"; [ "$2" = PASS ] || FAIL=1; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; }
coords(){ python3 - "$1" <<'PY'
import re,sys
x=open('ui.xml',encoding='utf-8',errors='ignore').read()
ms=list(re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x))
exact=[m for m in ms if m.group(1)==sys.argv[1]]
if exact:
 m=max(exact,key=lambda m:int(m.group(3))) if sys.argv[1] in ('首页','分类','笔记','管理','我的') else exact[0]
 print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); sys.exit()
for m in ms:
 if sys.argv[1] in m.group(1):
  print((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2); break
PY
}
tap(){ dump; c=$(coords "$1"); if [ -n "$c" ]; then adb shell input tap $c; sleep 1; return 0; fi; echo "tap miss: $1"; return 1; }
longpress(){ dump; c=$(coords "$1"); if [ -n "$c" ]; then adb shell input swipe $c $c 900; sleep 1; return 0; fi; echo "lp miss: $1"; return 1; }
wait_text(){ for i in $(seq 1 30); do dump; grep -q "$1" ui.xml && return 0; sleep 1; done; echo "wait miss: $1"; return 1; }
scroll_down(){ read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' '); adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 400; sleep 1; }
exists(){ adb shell "[ -e '$1' ] && echo yes || echo no" | tr -d '\r'; }

adb install -r app.apk || { say install FAIL; exit 1; }
say install PASS
adb shell pm grant $PKG android.permission.READ_MEDIA_VIDEO || true
adb shell rm -rf /sdcard/khtest
adb shell mkdir -p "/sdcard/khtest/极品" "/sdcard/khtest/直男" "/sdcard/khtest/评分_待删" "/sdcard/khtest/other"
for i in 1 2 3 4 5 6; do adb push sample1.mp4 "/sdcard/khtest/极品/g$i.mp4" >/dev/null; done
adb push sample2.mp4 "/sdcard/khtest/直男/b1.mp4" >/dev/null
adb shell "printf uniquetail >> '/sdcard/khtest/直男/b1.mp4'"
adb push sample2.mp4 "/sdcard/khtest/直男/b2.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/khtest/评分_待删/del1.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/khtest/评分_待删/del2.mp4" >/dev/null
adb push sample1.mp4 "/sdcard/khtest/random001.mp4" >/dev/null
# decoys: similar names, other folders, non-video
adb push sample1.mp4 "/sdcard/khtest/极品/g1-backup.mp4" >/dev/null
adb push sample2.mp4 "/sdcard/khtest/other/keep.mp4" >/dev/null
adb push sample3.mp4 "/sdcard/khtest/other/del1-copy.mp4" >/dev/null
echo decoy | adb shell "cat > /sdcard/khtest/notes.txt"
echo decoy | adb shell "cat > '/sdcard/khtest/评分_待删/del1.mp4.txt'"

adb shell am start -W -n $PKG/.MainActivity >/dev/null; sleep 4
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/khtest >/dev/null
if wait_text "今日推荐"; then say scan PASS; else say scan FAIL; adb shell ls -R /sdcard/khtest; exit 1; fi
sleep 4; dump
grep -q "小新搜索" ui.xml && say mascot_present PASS || say mascot_present FAIL
grep -q "换一部" ui.xml && say home_hero_rows PASS || say home_hero_rows FAIL
grep -q "随机一部" ui.xml && say home_mix_rows PASS || say home_mix_rows FAIL
sleep 3
tap "▶"; sleep 2; dump; adb shell screencap -p /sdcard/shot-detail.png; adb pull /sdcard/shot-detail.png shot-detail.png >/dev/null 2>&1
grep -q "expand_fullscreen" ui.xml && say hero_play PASS || say hero_play FAIL
adb logcat -d | grep KHDETAIL | tail -3
tap "expand_fullscreen" || adb shell input tap 160 300; sleep 2
read W H <<< $(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tr x ' ')
adb shell input swipe $((W/4)) $((H/2)) $((W*3/4)) $((H/2)) 600; sleep 2
adb logcat -d | grep -q "KHGESTURE.*seek_to=" && say gesture_seek PASS || say gesture_seek FAIL
tap "＋撸点"; sleep 1; dump
grep -q "◆" ui.xml && say point_add PASS || say point_add FAIL
tap "🔒锁屏"; sleep 1; dump
grep -q "解锁" ui.xml && say player_lock PASS || say player_lock FAIL
tap "🔓解锁"; sleep 1
adb shell input keyevent 4; sleep 2; dump
tap "expand_fullscreen" || adb shell input tap 160 300; sleep 2; dump
grep -q "◆" ui.xml && say point_persist PASS || say point_persist FAIL
longpress "◆"; sleep 1; dump
grep -q "删除这个撸点" ui.xml && say point_menu PASS || say point_menu FAIL
tap "删除这个撸点"; sleep 1; dump
grep -q "暂无撸点" ui.xml && say point_delete PASS || say point_delete FAIL
adb shell input keyevent 4; sleep 1
adb shell input keyevent 4; sleep 2; dump
grep -q "随机一部" ui.xml && say random_pick PASS || say random_pick FAIL
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null; sleep 4; dump

# quick rename + resume + search by new title (file name must stay)
tap "管理"; sleep 1; dump
tap "快速命名"; sleep 1
if wait_text "1 / 14"; then say rename_open PASS; else say rename_open FAIL; fi
dump; grep -q "建议标题" ui.xml && say rename_suggestion PASS || say rename_suggestion FAIL
tap "给它起个标题"; sleep 1
adb shell input text RenamedTitleX; sleep 1
tap "保存，下一部"; sleep 1; dump
grep -q "2 / 14" ui.xml && say rename_save_next PASS || say rename_save_next FAIL
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 4
tap "管理"; sleep 1
tap "快速命名"; sleep 1; dump
grep -q "2 / 14" ui.xml && say rename_resume PASS || say rename_resume FAIL
# actual-file rename: collision abort then success
tap "给它起个标题"; sleep 1
adb shell input text b1; sleep 1
tap "同步修改U盘文件名：关"; sleep 1
tap "保存，下一部"; sleep 2; dump
grep -q "2 / 14" ui.xml && [ "$(exists '/sdcard/khtest/直男/b2.mp4')" = yes ] && say rename_collision_abort PASS || say rename_collision_abort FAIL
tap "给它起个标题"; sleep 1
adb shell input text x; sleep 1
tap "保存，下一部"; sleep 2; dump
grep -q "3 / 14" ui.xml && [ "$(exists '/sdcard/khtest/直男/b1x.mp4')" = yes ] && [ "$(exists '/sdcard/khtest/直男/b2.mp4')" = no ] && say rename_actual_file PASS || say rename_actual_file FAIL
tap "先到这，进度已存"; sleep 1
tap "首页"; sleep 1
tap "搜索标题、模特、标签"; sleep 1
adb shell input text RenamedTitleX; sleep 2; dump
grep -q "共 1 部" ui.xml && grep -q "RenamedTitleX" ui.xml && say search_by_new_title PASS || say search_by_new_title FAIL
[ "$(exists '/sdcard/khtest/直男/b1.mp4')" = yes ] && say rename_file_untouched PASS || say rename_file_untouched FAIL
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1; sleep 4

tap "我的"; sleep 2; dump
grep -q "小新照片" ui.xml && say me_orbs PASS || say me_orbs FAIL
scroll_down; dump
grep -q "存储体检" ui.xml && say me_panel PASS || say me_panel FAIL
adb shell screencap -p /sdcard/me.png; adb pull /sdcard/me.png me.png >/dev/null 2>&1
# notes auto-record
tap "笔记"; sleep 1; dump
grep -q "记录此刻" ui.xml && grep -q "本周记录" ui.xml && say notes_page PASS || say notes_page FAIL
tap "● 记录此刻"; sleep 1; dump
grep -q "已保存" ui.xml && say record_instant PASS || say record_instant FAIL
tap "爽"; sleep 1
tap "完成"; sleep 1; dump
grep -q "本周记录 1 次" ui.xml && say auto_note_created PASS || say auto_note_created FAIL
for i in 1 2 3 4; do dump; grep -q "小新统计" ui.xml && break; scroll_down; done
grep -q "小新统计" ui.xml && say notes_stats PASS || say notes_stats FAIL

# quick tools hub + storage report + duplicate report
tap "管理"; sleep 1
tap "快速工具"; sleep 1; dump
grep -q "快速整理" ui.xml && grep -q "快速命名" ui.xml && grep -q "快速重复筛选" ui.xml && grep -q "快速删除待删" ui.xml && say tools_hub PASS || say tools_hub FAIL
for i in 1 2 3; do dump; grep -q "存储体检" ui.xml && break; scroll_down; done
tap "存储体检"; sleep 1; dump
grep -q "影库共" ui.xml && grep -q "最大的 10 部" ui.xml && say storage_report PASS || say storage_report FAIL
tap "‹ 回到我的"; sleep 1
tap "管理"; sleep 1
for i in 1 2 3; do dump; grep -q "快速重复筛选" ui.xml && break; scroll_down; done
tap "快速重复筛选"; sleep 1; dump
grep -q "组重复" ui.xml && grep -q "建议留" ui.xml && say duplicate_report PASS || say duplicate_report FAIL
adb shell input keyevent 4; sleep 1
tap "管理"; sleep 1

# group filter chips + preview limit
for i in 1 2 3 4 5 6 7 8; do dump; grep -q "全部组" ui.xml && break; scroll_down; done
grep -q "全部组" ui.xml && grep -q "极品" ui.xml && say group_chips PASS || say group_chips FAIL
grep -q 'text="g6"' ui.xml && say group_preview_limit FAIL || say group_preview_limit PASS
tap "极品"; sleep 1; dump
grep -q 'text="g6"' ui.xml && say group_filter PASS || say group_filter FAIL
tap "全部组"; sleep 1

# custom tag via quick sort
tap "开始快速整理" || scroll_down && tap "开始快速整理"
wait_text "/ 1" >/dev/null 2>&1 || true
for i in 1 2 3; do dump; grep -q "新标签" ui.xml && break; scroll_down; done
tap "＋ 新标签"; sleep 1
adb shell input text CustomTagX; sleep 1
tap "添加"; sleep 1; dump
grep -q "CustomTagX" ui.xml && say custom_tag_add PASS || say custom_tag_add FAIL
for i in 1 2 3; do dump; grep -q "保存，下一部" ui.xml && break; scroll_down; done
tap "保存，下一部"; sleep 1
tap "首页" || { adb shell input keyevent 4; sleep 1; tap "首页"; }
sleep 1; dump
grep -q "CustomTagX" ui.xml && say custom_tag_chip_row PASS || say custom_tag_chip_row FAIL
tap "CustomTagX"; sleep 1; dump
grep -q "共 1 部" ui.xml && say custom_tag_filter PASS || say custom_tag_filter FAIL
tap "全部"; sleep 1

# cleanup page: both actions, move to recycle, decoys untouched
tap "管理"; sleep 1
for i in 1 2 3 4 5 6; do dump; grep -q "快速删除待删" ui.xml && break; scroll_down; done
tap "快速删除待删"; sleep 1; dump
grep -q "移到回收站（可恢复）" ui.xml && grep -q "彻底删除（不可恢复）" ui.xml && say cleanup_two_actions PASS || say cleanup_two_actions FAIL
tap "移到回收站（可恢复）"; sleep 1; dump
grep -q "del1.mp4" ui.xml && grep -q "del2.mp4" ui.xml && say confirm_lists_names PASS || say confirm_lists_names FAIL
tap "移到回收站"; sleep 3; dump
grep -q "成功 2 部" ui.xml && say recycle_move_result PASS || say recycle_move_result FAIL
tap "知道了"; sleep 1
[ "$(exists '/sdcard/khtest/kh回收站/del1.mp4')" = yes ] && [ "$(exists '/sdcard/khtest/kh回收站/del2.mp4')" = yes ] \
  && [ "$(exists '/sdcard/khtest/评分_待删/del1.mp4')" = no ] && say recycle_files_moved PASS || say recycle_files_moved FAIL
[ "$(exists '/sdcard/khtest/other/del1-copy.mp4')" = yes ] && [ "$(exists '/sdcard/khtest/other/keep.mp4')" = yes ] \
  && [ "$(exists '/sdcard/khtest/notes.txt')" = yes ] && [ "$(exists '/sdcard/khtest/极品/g1-backup.mp4')" = yes ] \
  && [ "$(exists '/sdcard/khtest/评分_待删/del1.mp4.txt')" = yes ] && say decoys_untouched_move PASS || say decoys_untouched_move FAIL

# restore one, then permanent delete rest
tap "‹ 回到我的" || tap "我的"; sleep 1
for i in 1 2 3 4; do dump; grep -q 'text="回收站"' ui.xml && break; scroll_down; done
tap "回收站"; sleep 1; dump
grep -q "共 2 部" ui.xml && say recycle_list PASS || say recycle_list FAIL
tap "恢复"; sleep 3; dump
grep -q "成功 1 部" ui.xml && say restore_result PASS || say restore_result FAIL
tap "知道了"; sleep 1
R1=$(exists '/sdcard/khtest/评分_待删/del1.mp4'); R2=$(exists '/sdcard/khtest/评分_待删/del2.mp4')
{ [ "$R1" = yes ] || [ "$R2" = yes ]; } && say restore_file_back PASS || say restore_file_back FAIL
tap "清空回收站"; sleep 1; dump
grep -q "不可恢复" ui.xml && say perm_delete_confirm PASS || say perm_delete_confirm FAIL
tap "彻底删除"; sleep 3; dump
grep -q "成功 1 部" ui.xml && say perm_delete_result PASS || say perm_delete_result FAIL
tap "知道了"; sleep 1
[ "$(exists '/sdcard/khtest/kh回收站/del1.mp4')" = no ] && [ "$(exists '/sdcard/khtest/kh回收站/del2.mp4')" = no ] \
  && say perm_delete_file_gone PASS || say perm_delete_file_gone FAIL
[ "$(exists '/sdcard/khtest/other/del1-copy.mp4')" = yes ] && [ "$(exists '/sdcard/khtest/other/keep.mp4')" = yes ] \
  && [ "$(exists '/sdcard/khtest/notes.txt')" = yes ] && [ "$(exists '/sdcard/khtest/极品/g1-backup.mp4')" = yes ] \
  && say decoys_untouched_delete PASS || say decoys_untouched_delete FAIL

# long-press menu + multi-select batch assign (in group view)
tap "管理"; sleep 1
for i in 1 2 3 4 5 6 7 8; do dump; grep -q "全部组" ui.xml && break; scroll_down; done
tap "全部组"; sleep 1
for i in 1 2 3 4 5 6 7 8; do dump; grep -q 'text="极品"' ui.xml && break; scroll_down; done
tap "极品"; sleep 1
for i in 1 2 3 4; do dump; grep -q 'text="g1"' ui.xml && break; scroll_down; done
tap "g1"; sleep 3; dump
grep -q "全屏播放" ui.xml && grep -q "预览帧" ui.xml && grep -q "相关推荐" ui.xml && say detail_open PASS || say detail_open FAIL
for i in 1 2 3 4 5; do dump; grep -q "0:0" ui.xml && break; sleep 1; done
grep -q "正在抽帧" ui.xml && say detail_frames FAIL || say detail_frames PASS
tap "expand_fullscreen" || adb shell input tap 160 300; sleep 2
if wait_text "全屏"; then say detail_expand PASS; else say detail_expand FAIL; fi
adb shell input keyevent 4; sleep 2
adb shell input keyevent 4; sleep 2; dump
grep -q "快速整理" ui.xml && say detail_back PASS || say detail_back FAIL
longpress "g1"; sleep 1; dump
grep -q "编辑分组/标签/评分" ui.xml && grep -q "移到回收站" ui.xml && grep -q "彻底删除文件" ui.xml \
  && grep -q "进入多选模式" ui.xml && say longpress_menu PASS || say longpress_menu FAIL
tap "进入多选模式"; sleep 1; dump
grep -q "已选 1 部" ui.xml && say multiselect_enter PASS || say multiselect_enter FAIL
tap "g2"; sleep 1; dump
grep -q "已选 2 部" ui.xml && say multiselect_tap PASS || say multiselect_tap FAIL
tap "归到分组"; sleep 1
tap "直男"; sleep 1
tap "全部组"; sleep 1; dump
grep -q "直男(4)" ui.xml && say batch_assign_group PASS || say batch_assign_group FAIL
[ "$(exists '/sdcard/khtest/极品/g1.mp4')" = yes ] && [ "$(exists '/sdcard/khtest/极品/g2.mp4')" = yes ] \
  && say batch_assign_files_untouched PASS || say batch_assign_files_untouched FAIL

# external rename on computer, rescan reattaches metadata by fingerprint
adb shell mv "/sdcard/khtest/直男/b1.mp4" "/sdcard/khtest/直男/b1-ext.mp4"
adb shell am force-stop $PKG; sleep 1
adb shell am start -n $PKG/.MainActivity --es add_path /sdcard/khtest >/dev/null
sleep 8
tap "搜索标题、模特、标签"; sleep 1
adb shell input text RenamedTitleX; sleep 2; dump
grep -q "共 1 部" ui.xml && grep -q "RenamedTitleX" ui.xml && say external_rename_reattach PASS || say external_rename_reattach FAIL
[ "$(exists '/sdcard/khtest/直男/b1-ext.mp4')" = yes ] && [ "$(exists '/sdcard/khtest/other/keep.mp4')" = yes ] && say external_rename_decoys PASS || say external_rename_decoys FAIL

adb shell am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT 'https://x.com/test123' -n com.wikei.khyingku/.MainActivity >/dev/null 2>&1; sleep 2; dump
grep -q "待下载清单" ui.xml && grep -q "x.com/test123" ui.xml && say share_wishlist PASS || say share_wishlist FAIL
for pg in 首页 分类 笔记 管理 我的; do tap "$pg"; sleep 2; adb shell screencap -p /sdcard/shot-$pg.png; adb pull /sdcard/shot-$pg.png shot-$pg.png >/dev/null 2>&1; done
# perf: cold relaunch, cached covers + tab switching
adb shell am force-stop $PKG; sleep 1
START=$(date +%s)
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1
if wait_text "今日推荐"; then say cold_start_cache PASS; else say cold_start_cache FAIL; fi
THUMBS=$(adb shell run-as $PKG ls files/thumbs 2>/dev/null | wc -l)
adb logcat -d | grep -q "KHCOVER" && say cover_realtime_extract PASS || say cover_realtime_extract FAIL
[ "$THUMBS" -eq 0 ] && say thumb_disk_cache PASS || say thumb_disk_cache FAIL
for pg in 分类 笔记 管理 我的 首页 分类 管理 首页; do tap "$pg"; sleep 1; done
dump; grep -q "今日推荐" ui.xml && say tab_switch_smooth PASS || say tab_switch_smooth FAIL
adb logcat -d > logcat.txt
grep -q "FATAL EXCEPTION" logcat.txt && say no_crash FAIL || say no_crash PASS
echo "OVERALL $([ $FAIL = 0 ] && echo PASS || echo FAIL)"
exit $FAIL
