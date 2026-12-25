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
tap 320 645; sleep 6      # السهم: إلى آخر أسطورية
shot 2_legend
tap 830 875; sleep 10; shot 3_panel
tap 625 630; sleep 12; shot 4_ad
sleep 20; shot 4b_ad
sleep 25; shot 5_ad_end
adb shell input keyevent 4; sleep 8; shot 6_after; tap 910 80; sleep 4; shot 6a_menu
adb shell am force-stop $P; sleep 2
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1; sleep 40; shot 6b_menu
tap 830 875; sleep 15; shot 7_play
tap 820 500; sleep 60; tap 500 500; sleep 20; shot 8_race; sleep 15; shot 9_race
adb logcat -b crash -d > shots/crash.txt
adb logcat -d > shots/log_all.txt
adb logcat -d | grep -E "ActivityManager: |ANR" | grep -v "Start proc\|Killing" | tail -120 > shots/anr.txt
adb root; sleep 3; for f in $(adb shell ls /data/anr 2>/dev/null | tail -2); do adb shell cat /data/anr/$f | head -3000 > shots/trace_$f.txt; done
grep -iE "godot|CrazyAds|Ads|AndroidRuntime|FATAL|dlopen" shots/log_all.txt | tail -400 > shots/log.txt
rm shots/log_all.txt
adb shell dumpsys meminfo $P | head -40 > shots/mem.txt
true
