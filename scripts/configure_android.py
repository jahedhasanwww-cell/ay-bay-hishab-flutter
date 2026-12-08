import os
import re
import shutil

manifest_path = "android/app/src/main/AndroidManifest.xml"
with open(manifest_path, "r", encoding="utf-8") as f:
    xml = f.read()

xml = re.sub(r'android:label="[^"]*"', 'android:label="আয়-ব্যয়ের হিসাব"', xml, count=1)

perms = [
    '<uses-permission android:name="android.permission.INTERNET"/>',
    '<uses-permission android:name="android.permission.USE_BIOMETRIC"/>',
    '<uses-permission android:name="android.permission.USE_FINGERPRINT"/>',
    '<uses-permission android:name="android.permission.VIBRATE"/>',
    '<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>',
]
for p in perms:
    if p not in xml:
        xml = xml.replace("<application", "    " + p + "\n    <application", 1)

with open(manifest_path, "w", encoding="utf-8") as f:
    f.write(xml)

# Switch MainActivity to FlutterFragmentActivity for local_auth
for root, _, files in os.walk("android/app/src/main/kotlin"):
    for fn in files:
        if fn == "MainActivity.kt":
            kt_path = os.path.join(root, fn)
            with open(kt_path, "r", encoding="utf-8") as f:
                kt = f.read()
            kt = kt.replace(
                "import io.flutter.embedding.android.FlutterActivity",
                "import io.flutter.embedding.android.FlutterFragmentActivity",
            ).replace(": FlutterActivity()", ": FlutterFragmentActivity()")
            with open(kt_path, "w", encoding="utf-8") as f:
                f.write(kt)

# Configure consistent release signing keystore for seamless in-place updates
ks_src = "signing/aybay-release.jks"
if os.path.isfile(ks_src):
    shutil.copy2(ks_src, "android/app/aybay-release.jks")
    gradle_groovy = "android/app/build.gradle"
    gradle_kts = "android/app/build.gradle.kts"
    if os.path.isfile(gradle_groovy):
        with open(gradle_groovy, "r", encoding="utf-8") as f:
            g = f.read()
        signing_block = """    signingConfigs {
        release {
            storeFile file("aybay-release.jks")
            storePassword "aybay2026"
            keyAlias "aybay"
            keyPassword "aybay2026"
        }
    }

    buildTypes {"""
        if "signingConfigs {" not in g:
            g = g.replace("    buildTypes {", signing_block, 1)
        g = g.replace("signingConfig = signingConfigs.debug", "signingConfig = signingConfigs.release")
        g = g.replace("signingConfig signingConfigs.debug", "signingConfig signingConfigs.release")
        with open(gradle_groovy, "w", encoding="utf-8") as f:
            f.write(g)
    elif os.path.isfile(gradle_kts):
        with open(gradle_kts, "r", encoding="utf-8") as f:
            g = f.read()
        signing_block = """    signingConfigs {
        create("release") {
            storeFile = file("aybay-release.jks")
            storePassword = "aybay2026"
            keyAlias = "aybay"
            keyPassword = "aybay2026"
        }
    }

    buildTypes {"""
        if "signingConfigs {" not in g:
            g = g.replace("    buildTypes {", signing_block, 1)
        g = g.replace('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = signingConfigs.getByName("release")')
        with open(gradle_kts, "w", encoding="utf-8") as f:
            f.write(g)

print("AndroidManifest, MainActivity & Release Signing configured successfully.")
