mkdir -p shots
adb install -r emu/app.apk
adb shell monkey -p com.crazyrush.bench -c android.intent.category.LAUNCHER 1
sleep 15
# أول فتح على المحاكي يدور فيه الجهاز فيُغلق النشاط (كما في phone_test.sh): نفتح ثانية
adb shell pidof com.crazyrush.bench || adb shell monkey -p com.crazyrush.bench -c android.intent.category.LAUNCHER 1
sleep 60; adb exec-out screencap -p > shots/1.png
for i in $(seq 24); do sleep 15; adb logcat -d | grep -q BENCH && break; done
sleep 5; adb exec-out screencap -p > shots/2.png
adb logcat -d | grep -E "godot|AndroidRuntime|FATAL" | tail -80 > shots/log.txt
