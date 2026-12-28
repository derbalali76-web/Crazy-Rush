#!/bin/bash
mkdir -p shots
adb install -r ft.apk; adb logcat -c
adb shell am start -n com.crazyrush.filmtest/com.crazyrush.ads.FilmTest
for i in $(seq 30); do sleep 2; adb logcat -d | grep -q "FilmTest.*RESULT" && break; done
adb logcat -d | grep -E "FilmTest|AndroidRuntime" | tee shots/film.txt
adb root; sleep 3; adb pull /data/data/com.crazyrush.filmtest/files/t.mp4 shots/film.mp4
true
