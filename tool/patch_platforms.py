"""Run in CI after `flutter create`: adds permissions, deep links and app name to the generated platform files."""
import pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent

# ---------- Android ----------
man = root / "android/app/src/main/AndroidManifest.xml"
s = man.read_text()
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
man.write_text(s)

# minSdk 23 + release signing with our keystore
for name in ["android/app/build.gradle.kts", "android/app/build.gradle"]:
    g = root / name
    if not g.exists():
        continue
    t = g.read_text()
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
    g.write_text(t)
    print("patched", name)

# ---------- iOS ----------
plist = root / "ios/Runner/Info.plist"
if plist.exists():
    p = plist.read_text()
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
    plist.write_text(p)

# ---------- Windows ----------
rc = root / "windows/runner/main.cpp"
if rc.exists():
    c = rc.read_text().replace('L"dramani"', 'L"DRAMANI"')
    rc.write_text(c)
print("platform files patched")

# flutter create adds a default counter test that does not match this app
wt = root / "test/widget_test.dart"
if wt.exists() and "MyApp" in wt.read_text():
    wt.unlink()
    print("removed default widget_test.dart")
