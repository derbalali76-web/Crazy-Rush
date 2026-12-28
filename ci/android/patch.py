"""يضيف إضافة الإعلانات إلى قالب أندرويد قبل التصدير. usage: python3 ci/android/patch.py android/build"""
import pathlib, shutil, sys

APP_ID = "ca-app-pub-2543802268630336~7716851522"      # معرّف التجربة الرسمي من Google؛ يُبدَّل قبل النشر مع Ads.UNIT
b = pathlib.Path(sys.argv[1])
here = pathlib.Path(__file__).parent

d = b / "src/com/crazyrush/ads"
d.mkdir(parents=True, exist_ok=True)
shutil.copy(here / "CrazyAds.java", d)
for j in ["InviteActivity", "CrazyPlay", "Film", "ShareProvider", "DailyReceiver"]:
    shutil.copy(here / f"{j}.java", d)
(b / "res/xml").mkdir(parents=True, exist_ok=True)
(b / "res/xml/share_paths.xml").write_text('<?xml version="1.0" encoding="utf-8"?>\n<paths><files-path name="clips" path="clips/" /></paths>\n')
(b / "res/drawable").mkdir(parents=True, exist_ok=True)
(b / "res/drawable/ic_daily.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">
    <path android:fillColor="#FFFFFFFF" android:pathData="M5,2h2v20H5z M8,4h4v4H8z M16,4h4v4h-4z M12,8h4v4h-4z M8,12h4v3H8z M16,12h4v3h-4z" />
</vector>
""")
shutil.copy(here / "crazy.pro", b)


def sub(name, a, c):
    f = b / name
    t = f.read_text()
    assert t.count(a) == 1, (name, a, t.count(a))
    f.write_text(t.replace(a, c))


sub("build.gradle", 'implementation "androidx.fragment:fragment:$versions.fragmentVersion"',
    'implementation "androidx.fragment:fragment:$versions.fragmentVersion"\n    implementation "com.google.android.gms:play-services-ads:24.4.0"'
    '\n    implementation "com.android.billingclient:billing:8.3.0"'
    '\n    implementation "com.google.android.gms:play-services-auth-blockstore:16.4.0"'
    '\n    implementation "com.google.android.play:review:2.0.2"')
sub("build.gradle", "        release {\n            // Signing",
    "        release {\n            minifyEnabled true\n            shrinkResources false\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'crazy.pro'\n            // Signing")
sub("AndroidManifest.xml", "        <profileable", f"""        <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="{APP_ID}" />
        <meta-data android:name="org.godotengine.plugin.v2.CrazyAds" android:value="com.crazyrush.ads.CrazyAds" />
        <meta-data android:name="org.godotengine.plugin.v2.CrazyPlay" android:value="com.crazyrush.ads.CrazyPlay" />
        <receiver android:name="com.crazyrush.ads.DailyReceiver" android:exported="false" />
        <provider android:name="com.crazyrush.ads.ShareProvider" android:authorities="${{applicationId}}.share" android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/share_paths" />
        </provider>

        <profileable""")
# اللعبة مناسبة للأطفال: بلا معرّف إعلاني
sub("AndroidManifest.xml", "    <application", """    <uses-permission android:name="com.android.vending.BILLING" />
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="com.google.android.gms.permission.AD_ID" tools:node="remove" />
    <uses-permission android:name="android.permission.ACCESS_ADSERVICES_AD_ID" tools:node="remove" />
    <uses-permission android:name="android.permission.ACCESS_ADSERVICES_TOPICS" tools:node="remove" />
    <uses-permission android:name="android.permission.ACCESS_ADSERVICES_ATTRIBUTION" tools:node="remove" />

    <application""")
# Google Play يشترط استهداف أندرويد 16 منذ 31 أغسطس 2026
sub("config.gradle", "compileSdk         : 35", "compileSdk         : 36")
sub("config.gradle", "targetSdk          : 35", "targetSdk          : 36")
(b / "gradle.properties").open("a").write("\nandroid.suppressUnsupportedCompileSdk=36\n")
# مع أندرويد 16 يتغير زر الرجوع ولا يصل إلى المحرك، فنبقي السلوك المعروف
sub("AndroidManifest.xml", '        android:allowBackup="false"', '        android:enableOnBackInvokedCallback="false"\n        android:allowBackup="false"')
# رابط الدعوة إلى غرفة: crazyrush://room/12345 (InviteActivity تترك الرمز للعبة ثم تعيدها إلى الواجهة)
sub("AndroidManifest.xml", """        </activity>

    </application>""", """        </activity>
        <activity
            android:name="com.crazyrush.ads.InviteActivity"
            android:exported="true"
            android:theme="@android:style/Theme.NoDisplay"
            android:taskAffinity=""
            android:excludeFromRecents="true">
            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="crazyrush" android:host="room" />
            </intent-filter>
        </activity>

    </application>""")
print("patched", b)
