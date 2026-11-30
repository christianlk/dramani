"""Run in CI after `flutter create`: adds permissions, deep links and app name to the generated platform files."""
import pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent

# ---------- Android ----------
man = root / "android/app/src/main/AndroidManifest.xml"
s = man.read_text(encoding="utf-8")
perms = """    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.CAMERA"/>
    <queries>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
        <intent><action android:name="android.support.customtabs.action.CustomTabsService"/></intent>
    </queries>
"""
if "android.permission.INTERNET" not in s:
    s = s.replace("<application", perms + "    <application", 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="DRAMANI"', s, count=1)
links = """            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="com.dramani.app" android:host="login-callback"/>
            </intent-filter>
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="dramani" android:host="invite"/>
            </intent-filter>
"""
if "login-callback" not in s:
    idx = s.index("</activity>")
    s = s[:idx] + links + "        " + s[idx:]
man.write_text(s, encoding="utf-8")

# minSdk 23 + release signing with our keystore
for name in ["android/app/build.gradle.kts", "android/app/build.gradle"]:
    g = root / name
    if not g.exists():
        continue
    t = g.read_text(encoding="utf-8")
    t = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 23", t)
    t = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 23", t)
    # the invite page opens the app by package name com.dramani.app (flutter create would give com.dramani.dramani)
    t = re.sub(r'applicationId\s*=\s*"[^"]*"', 'applicationId = "com.dramani.app"', t)
    t = re.sub(r'applicationId\s+"[^"]*"', 'applicationId "com.dramani.app"', t)
    keystore = root / "keystore/dramani.jks"
    if name.endswith(".kts") and "dramaniRelease" not in t and keystore.exists():
        t = t.replace("    buildTypes {", """    signingConfigs {
        create("dramaniRelease") {
            storeFile = file("../../keystore/dramani.jks")
            storePassword = System.getenv("DRAMANI_KS_PASS")
            keyAlias = "dramani"
            keyPassword = System.getenv("DRAMANI_KS_PASS")
        }
    }
    buildTypes {""", 1)
        t = t.replace('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = signingConfigs.getByName("dramaniRelease")')
    g.write_text(t, encoding="utf-8")
    print("patched", name)

# Release lint crashes inside some plugins (image_picker); it is not needed to build the APK.
for name in ["android/build.gradle.kts", "android/build.gradle"]:
    g = root / name
    if g.exists() and "lintVital" not in g.read_text(encoding="utf-8"):
        g.write_text(g.read_text(encoding="utf-8") + """
subprojects {
    tasks.matching { it.name.contains("lintVital") || it.name.contains("lintAnalyze") }.configureEach { enabled = false }
}
""", encoding="utf-8")
        print("lint disabled in", name)

# ---------- iOS ----------
plist = root / "ios/Runner/Info.plist"
if plist.exists():
    p = plist.read_text(encoding="utf-8")
    extra = """	<key>CFBundleURLTypes</key>
	<array>
		<dict><key>CFBundleURLSchemes</key><array><string>com.dramani.app</string><string>dramani</string></array></dict>
	</array>
	<key>NSCameraUsageDescription</key>
	<string>Pour photographier votre pièce d'identité lors de la vérification.</string>
	<key>NSPhotoLibraryUsageDescription</key>
	<string>Pour choisir l'affiche et les vidéos de vos dramas.</string>
	<key>io.flutter.embedded_views_preview</key>
	<true/>
"""
    if "CFBundleURLTypes" not in p:
        p = p.replace("<dict>", "<dict>\n" + extra, 1)
    p = re.sub(r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*", r"\1DRAMANI", p)
    plist.write_text(p, encoding="utf-8")

# ---------- Windows ----------
cm = root / "windows/CMakeLists.txt"
if cm.exists() and "_SILENCE_EXPERIMENTAL_COROUTINE" not in cm.read_text(encoding="utf-8"):
    c = cm.read_text(encoding="utf-8")
    c = re.sub(r"(project\([^)]*\)\n)", r"\1add_compile_definitions(_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS)\n", c, count=1)
    cm.write_text(c, encoding="utf-8")
    print("windows coroutine define added")
rc = root / "windows/runner/main.cpp"
if rc.exists():
    c = rc.read_text(encoding="utf-8").replace('L"dramani"', 'L"DRAMANI"')
    rc.write_text(c, encoding="utf-8")
print("platform files patched")

# flutter create adds a default counter test that does not match this app
wt = root / "test/widget_test.dart"
if wt.exists() and "MyApp" in wt.read_text(encoding="utf-8"):
    wt.unlink()
    print("removed default widget_test.dart")
