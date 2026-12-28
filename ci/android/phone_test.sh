#!/bin/bash
# لقطات من المحاكي بعد أوقات محددة، ولمسات: الشخصية الأسطورية ثم الإعلان.
mkdir -p shots
P=com.crazyrush.game
adb shell getprop ro.product.cpu.abilist | tee shots/abi.txt
if [ -f old.apk ]; then      # للمقارنة: النسخة السابقة بالمحرك الرسمي
  adb install -r old.apk; adb logcat -c; adb shell monkey -p $P -c android.intent.category.LAUNCHER 1; sleep 40
  adb exec-out screencap -p > shots/0_old.png; adb logcat -b crash -d > shots/crash_old.txt; adb logcat -d | grep -i godot | tail -60 > shots/log_old.txt
  adb uninstall $P; adb logcat -c; adb logcat -b crash -c
fi
adb install -r app.apk 2>&1 | tee shots/install.txt
adb logcat -c
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1
shot(){ adb exec-out screencap -p > shots/$1.png; }
sleep 45; shot 1_open
S=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1); A=${S%x*}; B=${S#*x}
W=$(( A > B ? A : B )); H=$(( A > B ? B : A ))
tap(){ adb shell input tap $(( W * $1 / 1000 )) $(( H * $2 / 1000 )); }
echo "$W x $H" >> shots/abi.txt
adb shell "run-as $P ls files" >> shots/abi.txt 2>&1
if [ "$PART" = shop ]; then      # سريع: المتجر والإعدادات وسباق
  tap 922 53; sleep 10; shot 1_gems; tap 250 330; sleep 4; shot 2_tap; adb shell input keyevent 4; sleep 5
  tap 977 62; sleep 7; shot 3_settings; tap 600 500; sleep 4; shot 4_lang; adb shell input keyevent 4; sleep 5; shot 5_back
  adb shell am force-stop $P; sleep 2; adb shell monkey -p $P -c android.intent.category.LAUNCHER 1; sleep 40
  tap 830 875; sleep 15; tap 820 500; sleep 75; for i in 1 2 3; do tap 500 500; sleep 25; shot 6_race$i; done
  adb logcat -b crash -d > shots/crash.txt; adb logcat -d | grep -iE "godot|CrazyPlay|Billing|AndroidRuntime|FATAL" | tail -200 > shots/log.txt; adb shell dumpsys meminfo $P | head -40 > shots/mem.txt
  exit 0
fi
tap 320 645; sleep 6      # السهم: إلى آخر أسطورية
shot 2_legend
tap 830 875; sleep 10; shot 3_panel
tap 625 630; sleep 14; shot 4_ad
sleep 20; shot 4b_ad
sleep 25; shot 5_ad_end
adb shell input keyevent 4; sleep 8; shot 6_after; tap 910 80; sleep 4; shot 6a_menu
adb shell am force-stop $P; sleep 2
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1; sleep 40; shot 6b_menu
tap 830 875; sleep 15; shot 7_play
tap 820 500; sleep 60; tap 500 500; sleep 20; shot 8_race; sleep 45; shot 9_race
# تغيير الاسم بلوحة مفاتيح حقيقية، ثم غرفة الأصدقاء عبر الإنترنت على الخادم الحقيقي
adb shell settings put secure show_ime_with_hard_keyboard 1
adb shell am force-stop $P; sleep 2
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1; sleep 40
tap 160 90; sleep 6; shot a_account; tap 657 883; sleep 6; shot b_keyboard
adb shell input keyevent 67 67 67 67 67 67 67; adb shell input text NOUR; sleep 3; shot c_typed
adb shell input keyevent 66; sleep 6; shot d_saved
adb shell am force-stop $P; sleep 2
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1; sleep 40; shot e_name
tap 826 555; sleep 6; shot f_friends; tap 475 343; sleep 12; shot g_room
tap 163 338; sleep 8; shot h_share; adb shell input keyevent 4; sleep 6; shot i_room; adb shell input keyevent 4; sleep 5; shot j_back; adb shell input keyevent 4; sleep 5; shot k_menu
# الترقية، ثم الصدارة على الخادم الحقيقي: انضمام فحذف السجل نفسه
tap 269 648; sleep 6; shot n_upgrade; adb shell input keyevent 4; sleep 5
tap 328 914; sleep 6; shot n_map; tap 580 765; sleep 4; tap 435 915; sleep 4; shot n_stage; adb shell input keyevent 4; sleep 3; adb shell input keyevent 4; sleep 5
tap 78 914; sleep 7; shot n_daily; adb shell input keyevent 4; sleep 5
tap 837 422; sleep 7; shot o_leader; tap 641 737; sleep 10; shot p_joined
tap 166 912; sleep 5; shot q_profile; tap 483 646; sleep 2; tap 483 646; sleep 8; shot r_deleted; adb shell input keyevent 4; sleep 5
# حفظ التقدم على الخادم الحقيقي، ثم متجر الجواهر (بلا حساب بلاي: لا أسعار)، ثم اللغات
tap 160 90; sleep 6; tap 903 883; sleep 12; shot s_save; adb shell input keyevent 4; sleep 5; shot s_back
tap 922 53; sleep 8; shot s_gems; adb shell input keyevent 4; sleep 5
tap 987 62; sleep 7; shot s_settings; adb shell input keyevent 4; sleep 5; shot s_menu
# رابط دعوة: واللعبة مفتوحة، ثم وهي مغلقة (الغرفة غير موجودة فتظهر رسالة)
adb shell am start -a android.intent.action.VIEW -d crazyrush://room/12345 -p $P; sleep 9; shot l_invite
adb shell am force-stop $P; sleep 2; adb shell am start -a android.intent.action.VIEW -d crazyrush://room/12345 -p $P; sleep 42; shot m_invite_cold
adb logcat -b crash -d > shots/crash.txt
adb logcat -d > shots/log_all.txt
adb logcat -d | grep -E "ActivityManager: |ANR" | grep -v "Start proc\|Killing" | tail -120 > shots/anr.txt
adb root; sleep 3; for f in $(adb shell ls /data/anr 2>/dev/null | tail -2); do adb shell cat /data/anr/$f | head -3000 > shots/trace_$f.txt; done
grep -iE "godot|CrazyAds|Ads|AndroidRuntime|FATAL|dlopen" shots/log_all.txt | tail -400 > shots/log.txt
rm shots/log_all.txt
adb shell dumpsys meminfo $P | head -40 > shots/mem.txt
true
