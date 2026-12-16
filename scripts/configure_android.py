import glob
import json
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

# Locate google-services.json anywhere common (handles Chrome re-downloads like google-services (1).json too)
gs_candidates = []
for pattern in [
    "google-services.json",
    "google-services*.json",
    "android/app/google-services.json",
    "signing/google-services*.json",
    "assets/google-services*.json",
    "lib/google-services*.json",
]:
    for match in sorted(glob.glob(pattern)):
        if os.path.isfile(match) and match not in gs_candidates:
            gs_candidates.append(match)

has_google_services = False
if gs_candidates:
    src_gs = gs_candidates[0]
    dst_gs = "android/app/google-services.json"
    if os.path.abspath(src_gs) != os.path.abspath(dst_gs):
        shutil.copy2(src_gs, dst_gs)
    has_google_services = True
    print(f"Found google-services.json at: {src_gs} -> copied to {dst_gs}")
    try:
        with open(dst_gs, "r", encoding="utf-8") as f:
            gs_data = json.load(f)
        clients = gs_data.get("client", [])
        for c in clients:
            pkg = c.get("client_info", {}).get("android_client_info", {}).get("package_name", "")
            oauth = c.get("oauth_client", [])
            print(f"  Firebase client package: {pkg} | oauth_client count: {len(oauth)}")
    except Exception as e:
        print(f"  Warning parsing google-services.json: {e}")
else:
    print("No google-services.json found in repository; building with Dart FirebaseOptions fallback.")

if has_google_services:
    settings_groovy = "android/settings.gradle"
    settings_kts = "android/settings.gradle.kts"
    if os.path.isfile(settings_groovy):
        with open(settings_groovy, "r", encoding="utf-8") as f:
            s = f.read()
        if "com.google.gms.google-services" not in s:
            s = re.sub(
                r"""(id\s+["']org\.jetbrains\.kotlin\.android["'])""",
                'id "com.google.gms.google-services" version "4.4.2" apply false\n    \\1',
                s,
                count=1,
            )
            with open(settings_groovy, "w", encoding="utf-8") as f:
                f.write(s)
            print("Injected google-services plugin into android/settings.gradle")
    elif os.path.isfile(settings_kts):
        with open(settings_kts, "r", encoding="utf-8") as f:
            s = f.read()
        if "com.google.gms.google-services" not in s:
            s = re.sub(
                r"""(id\(["']org\.jetbrains\.kotlin\.android["']\))""",
                'id("com.google.gms.google-services") version "4.4.2" apply false\n    \\1',
                s,
                count=1,
            )
            with open(settings_kts, "w", encoding="utf-8") as f:
                f.write(s)
            print("Injected google-services plugin into android/settings.gradle.kts")

# Configure minSdk 23 (required by firebase_auth v5), release signing keystore & optional google-services plugin
ks_src = "signing/aybay-release.jks"
if os.path.isfile(ks_src):
    shutil.copy2(ks_src, "android/app/aybay-release.jks")

gradle_groovy = "android/app/build.gradle"
gradle_kts = "android/app/build.gradle.kts"

if os.path.isfile(gradle_groovy):
    with open(gradle_groovy, "r", encoding="utf-8") as f:
        g = f.read()
    g = re.sub(r"minSdk\s*=?\s*flutter\.minSdkVersion", "minSdk = 23", g)
    g = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 23", g)
    if has_google_services and "com.google.gms.google-services" not in g:
        g = re.sub(
            r"""(id\s+["']dev\.flutter\.flutter-gradle-plugin["'])""",
            '\\1\n    id "com.google.gms.google-services"',
            g,
            count=1,
        )
        print("Applied google-services plugin in android/app/build.gradle")
    if os.path.isfile(ks_src):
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
    g = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 23", g)
    if has_google_services and "com.google.gms.google-services" not in g:
        g = re.sub(
            r"""(id\(["']dev\.flutter\.flutter-gradle-plugin["']\))""",
            '\\1\n    id("com.google.gms.google-services")',
            g,
            count=1,
        )
        print("Applied google-services plugin in android/app/build.gradle.kts")
    if os.path.isfile(ks_src):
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

print("AndroidManifest, MainActivity, minSdk 23, Firebase & Release Signing configured successfully.")
