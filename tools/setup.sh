#!/usr/bin/env bash
# One-time project setup. Run from anywhere:   bash tools/setup.sh
# 1) generates the Flutter android/ scaffold that matches YOUR Flutter version
# 2) wires Lemex's native engine into it (gradle script, manifest, properties)
# Safe to run more than once.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null 2>&1; then
  echo "flutter was not found in PATH" >&2
  exit 1
fi

# --- 1. Flutter scaffold (does not overwrite existing files) -----------------
if [ ! -f android/app/build.gradle ] && [ ! -f android/app/build.gradle.kts ]; then
  cp -r lib /tmp/lemex_lib_backup_$$
  flutter create --org com.lemex --project-name lemex --platforms=android .
  # keep our sources even if the generator touched them
  rm -rf lib && cp -r /tmp/lemex_lib_backup_$$ lib && rm -rf /tmp/lemex_lib_backup_$$
  rm -rf test
fi

# flutter create writes an analysis_options.yaml that needs flutter_lints; use ours.
cat > analysis_options.yaml <<'OPT'
# Lemex does not use flutter_lints; keep the analyzer defaults.
analyzer:
  errors:
    deprecated_member_use: ignore
OPT

APP_GRADLE=""
APP_GRADLE_KTS=0
if [ -f android/app/build.gradle.kts ]; then APP_GRADLE=android/app/build.gradle.kts; APP_GRADLE_KTS=1;
elif [ -f android/app/build.gradle ]; then APP_GRADLE=android/app/build.gradle; fi
[ -n "$APP_GRADLE" ] || { echo "android/app/build.gradle(.kts) not found" >&2; exit 1; }

# --- 2a. gradle: apply lemex.gradle -------------------------------------------
if ! grep -q "lemex.gradle" "$APP_GRADLE"; then
  if [ "$APP_GRADLE_KTS" = "1" ]; then
    printf '\napply(from = "lemex.gradle")\n' >> "$APP_GRADLE"
  else
    printf '\napply from: "lemex.gradle"\n' >> "$APP_GRADLE"
  fi
  echo "patched $APP_GRADLE"
fi

# --- 2b. gradle.properties -----------------------------------------------------
touch android/gradle.properties
if ! grep -q "^lemex.cloudstream" android/gradle.properties; then
  printf '\n# Set to true to compile CloudStream (.cs3) plugin support (see README)\nlemex.cloudstream=true\n' >> android/gradle.properties
fi
sed -i 's/^lemex.cloudstream=false/lemex.cloudstream=true/' android/gradle.properties

# Low-memory phones: single worker, Kotlin compiles inside the Gradle JVM.
for kv in "org.gradle.workers.max=1" "org.gradle.parallel=false" "kotlin.compiler.execution.strategy=in-process"; do
  k="${kv%%=*}"
  grep -q "^$k=" android/gradle.properties || echo "$kv" >> android/gradle.properties
done

# --- 2c. manifest ---------------------------------------------------------------
M=android/app/src/main/AndroidManifest.xml
if ! grep -q "android.permission.INTERNET" "$M"; then
  sed -i '0,/<manifest[^>]*>/s//&\n    <uses-permission android:name="android.permission.INTERNET"\/>/' "$M"
fi
for PERM in REQUEST_INSTALL_PACKAGES QUERY_ALL_PACKAGES; do
  if ! grep -q "android.permission.$PERM" "$M"; then
    sed -i "0,/<manifest[^>]*>/s//&\\n    <uses-permission android:name=\"android.permission.$PERM\"\/>/" "$M"
  fi
done
if ! grep -q "usesCleartextTraffic" "$M"; then
  sed -i 's/<application/<application android:usesCleartextTraffic="true"/' "$M"
fi
sed -i 's/android:label="[^"]*"/android:label="Lemex"/' "$M"
# Flutter refuses to build without the v2 embedding marker.
if ! grep -q "flutterEmbedding" "$M"; then
  sed -i 's#</application>#        <meta-data android:name="flutterEmbedding" android:value="2" />\n    </application>#' "$M"
fi

flutter pub get
echo
echo "Done. Build with:  flutter build apk --release --split-per-abi"
