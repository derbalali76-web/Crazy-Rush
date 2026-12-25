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
for i in 1 2 3 4 5; do sleep 15; shot 1_open$i; adb shell top -b -n 1 | grep crazyrush >> shots/top.txt; adb shell dumpsys gfxinfo $P 2>/dev/null | grep -i "total frames" >> shots/top.txt; done
adb shell dumpsys SurfaceFlinger | grep -i "crazyrush" | head -8 >> shots/top.txt
S=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1); A=${S%x*}; B=${S#*x}
W=$(( A > B ? A : B )); H=$(( A > B ? B : A ))
tap(){ adb shell input tap $(( W * $1 / 1000 )) $(( H * $2 / 1000 )); }
echo "$W x $H" >> shots/abi.txt
adb shell "run-as $P ls files" >> shots/abi.txt 2>&1
tap 320 645; sleep 6      # السهم: إلى آخر أسطورية
shot 2_legend
tap 830 875; sleep 10; shot 3_panel
tap 625 630; sleep 25; shot 4_ad
sleep 45; shot 5_ad_end
adb shell input keyevent 4; sleep 5; shot 6_after
adb shell am force-stop $P; sleep 2
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1; sleep 40; shot 6b_menu
tap 830 875; sleep 15; shot 7_play
tap 500 500; sleep 5; tap 500 850; sleep 60; shot 8_race
adb logcat -b crash -d > shots/crash.txt
adb logcat -d > shots/log_all.txt
grep -iE "godot|CrazyAds|Ads|AndroidRuntime|FATAL|dlopen" shots/log_all.txt | tail -400 > shots/log.txt
rm shots/log_all.txt
adb shell dumpsys meminfo $P | head -40 > shots/mem.txt
true
