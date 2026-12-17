"""Prepare a freshly generated Flutter Android folder for Digi Vincent.

    python tools/patch_android.py android

* AndroidManifest.xml: INTERNET + RECORD_AUDIO permissions; <queries> for the Android
  speech recognizer (needed by speech_to_text on Android 11+); usesCleartextTraffic
  (both backends are plain http://); app label "Digi Vincent"
* app/build.gradle(.kts): minSdk 24 (the audio/camera plugins need a newer Android)
Safe to run more than once.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path
from urllib.parse import unquote, urlparse

PERMISSIONS = ["INTERNET", "RECORD_AUDIO"]
MIN_SDK = 24
_LEGACY_KOTLIN_OPTIONS = re.compile(
    r"\n?[ \t]*kotlinOptions\s*\{\s*jvmTarget\s*=\s*"
    r"(?:JavaVersion\.VERSION_(\d+)|['\"](\d+)['\"])(?:\.toString\(\))?\s*\}"
)


def patch(text: str) -> str:
    """Patch the text of AndroidManifest.xml."""
    lines = [
        f'    <uses-permission android:name="android.permission.{p}"/>'
        for p in PERMISSIONS
        if f"android.permission.{p}" not in text
    ]
    if lines:
        text = re.sub(r"(<manifest[^>]*>)", r"\1\n" + "\n".join(lines), text, count=1)
    if "usesCleartextTraffic" not in text:
        text = text.replace(
            "<application", '<application\n        android:usesCleartextTraffic="true"', 1
        )
    text = re.sub(r'android:label="[^"]*"', 'android:label="Digi Vincent"', text, count=1)
    if "android.speech.RecognitionService" not in text:
        action = '<action android:name="android.speech.RecognitionService"/>'
        speech = f"        <intent>{action}</intent>"
        if "<queries>" in text:
            text = text.replace("<queries>", "<queries>\n" + speech, 1)
        else:
            block = f"    <queries>\n{speech}\n    </queries>\n"
            text = text.replace("</manifest>", block + "</manifest>", 1)
    return text


def patch_gradle(text: str) -> str:
    """Raise minSdk in app/build.gradle.kts (Kotlin DSL) or app/build.gradle (Groovy)."""
    text = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", f"minSdk = {MIN_SDK}", text)
    text = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", f"minSdkVersion {MIN_SDK}", text)
    return text


def patch_plugin_gradle(text: str) -> str:
    """Migrate legacy Groovy plugin kotlinOptions blocks for Kotlin 2.4+ / Gradle 9+."""
    match = _LEGACY_KOTLIN_OPTIONS.search(text)
    if not match:
        return text
    jvm = match.group(1) or match.group(2) or "11"
    text = _LEGACY_KOTLIN_OPTIONS.sub("", text, count=1)
    if "org.jetbrains.kotlin.gradle.tasks.KotlinCompile" not in text:
        block = (
            "\ntasks.withType(org.jetbrains.kotlin.gradle.tasks.KotlinCompile).configureEach {\n"
            "    compilerOptions {\n"
            f"        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_{jvm})\n"
            "    }\n"
            "}\n"
        )
        text = text.rstrip() + "\n" + block
    return text


def _plugin_root(root_uri: str, config_dir: Path) -> Path:
    if root_uri.startswith("file:"):
        path = unquote(urlparse(root_uri).path)
        if re.match(r"^/[A-Za-z]:", path):
            path = path[1:]
        return Path(path)
    return (config_dir / root_uri).resolve()


def patch_pub_plugins(project_dir: Path) -> None:
    """Patch older pub plugins (e.g. flutter_tts) so they compile under Kotlin 2.4+."""
    pkg_config = project_dir / ".dart_tool" / "package_config.json"
    if not pkg_config.exists():
        return
    data = json.loads(pkg_config.read_text(encoding="utf-8"))
    for pkg in data.get("packages", []):
        root_uri = pkg.get("rootUri")
        if not root_uri:
            continue
        gradle = _plugin_root(root_uri, pkg_config.parent) / "android" / "build.gradle"
        if gradle.exists():
            old = gradle.read_text(encoding="utf-8")
            new = patch_plugin_gradle(old)
            if new != old:
                gradle.write_text(new, encoding="utf-8")
                print(f"Patched plugin {gradle}")


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 1
    android = Path(sys.argv[1])
    manifest = android / "app" / "src" / "main" / "AndroidManifest.xml"
    manifest.write_text(patch(manifest.read_text(encoding="utf-8")), encoding="utf-8")
    print(f"Patched {manifest}")
    for name in ("build.gradle.kts", "build.gradle"):
        gradle = android / "app" / name
        if gradle.exists():
            gradle.write_text(patch_gradle(gradle.read_text(encoding="utf-8")), encoding="utf-8")
            print(f"Patched {gradle}")
    patch_pub_plugins(android.resolve().parent)
    return 0


if __name__ == "__main__":
    sys.exit(main())
