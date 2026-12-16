#!/usr/bin/env bash
# Збирає Svitlo Пінг (APK) інструментами Android SDK, без Gradle.
# Потрібно: ANDROID_HOME (є на GitHub Actions), JDK 17.
# Ключ підпису: змінні KS_B64 (keystore у base64) і KS_PASS (секрети ANDROID_KS_B64, ANDROID_KS_PASS).
# Без них виходить svitlo-ping-TEST.apk з тимчасовим підписом — лише для тестів, людям НЕ давати: поверх старої версії не встановиться.
# Відбиток постійного підпису — у signer.txt; APK з іншим підписом збірка не випустить.
set -euo pipefail
cd "$(dirname "$0")"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
BT="$SDK/build-tools/$(ls "$SDK/build-tools" | sort -V | tail -1)"
PLAT_NAME="$(ls "$SDK/platforms" | grep -E '^android-[0-9]+$' | sort -V | tail -1)"
JAR="$SDK/platforms/$PLAT_NAME/android.jar"
API="${PLAT_NAME#android-}"
TARGET=$(( API > 36 ? 36 : API ))          # поведінку перевіряли до Android 16; на 17 працює як застосунок для 16
MIN=19                                     # Android 4.4
CODE="${VERSION_CODE:-$(( ${GITHUB_RUN_NUMBER:-1} + 100 ))}"
NAME="${VERSION_NAME:-1.1.${GITHUB_RUN_NUMBER:-0}}"
echo "build-tools: $BT"; echo "platform: $PLAT_NAME (target $TARGET, min $MIN)"; echo "version: $NAME ($CODE)"

rm -rf out && mkdir -p out/gen out/classes out/dex
cat > out/gen/BuildInfo.java <<EOF
package ua.svitlo.ping;
final class BuildInfo { static final String VERSION = "$NAME"; private BuildInfo() {} }
EOF

"$BT/aapt2" compile --dir res -o out/res.zip
"$BT/aapt2" link -o out/base.apk -I "$JAR" --manifest AndroidManifest.xml out/res.zip \
  --min-sdk-version $MIN --target-sdk-version $TARGET --version-code "$CODE" --version-name "$NAME" \
  --java out/gen --auto-add-overlay
javac -nowarn -Xlint:-options -encoding UTF-8 -source 1.8 -target 1.8 -bootclasspath "$JAR" -d out/classes \
  $(find src out/gen -name '*.java')
"$BT/d8" --release --min-api $MIN --lib "$JAR" --output out/dex $(find out/classes -name '*.class')
( cd out/dex && zip -q -u ../base.apk classes.dex )
"$BT/zipalign" -p -f 4 out/base.apk out/aligned.apk

if [ -n "${KS_B64:-}" ]; then
  printf '%s' "$KS_B64" | tr -d '[:space:]' | base64 -d > out/release.jks; KS=out/release.jks; PASS="$(printf '%s' "${KS_PASS:-}" | tr -d '[:space:]')"; OUT=out/svitlo-ping.apk
else
  OUT=out/svitlo-ping-TEST.apk
  echo "⚠️ Немає ключа підпису — тимчасовий, файл лише для тестів: $OUT"
  keytool -genkeypair -keystore out/tmp.jks -storepass tmppass -keypass tmppass -alias svitlo -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Svitlo test" >/dev/null 2>&1
  KS=out/tmp.jks; PASS=tmppass
fi
"$BT/apksigner" sign --ks "$KS" --ks-pass "pass:$PASS" --ks-key-alias svitlo --min-sdk-version $MIN --out "$OUT" out/aligned.apk
"$BT/apksigner" verify --verbose --min-sdk-version $MIN "$OUT" | head -8
rm -f out/release.jks
CERT="$("$BT/apksigner" verify --print-certs --min-sdk-version $MIN "$OUT")"
if [ "$OUT" = out/svitlo-ping.apk ] && [[ "$CERT" != *"SHA-256 digest: $(cat signer.txt)"* ]]; then
  echo "❌ Підпис не той, що в попередніх версіях (signer.txt), — поверх не встановиться. Перевірте секрети."; rm -f "$OUT"; exit 1
fi
ls -la "$OUT"

# Лише для тесту ключа (він іде тільки через https): той самий код + сертифікат тестового сервера, тимчасовий підпис. Людям цей файл не дається.
if [ -n "${KEYTEST:-}" ]; then
  mkdir -p out/keytest/res && cp -r res/* out/keytest/res/ && cd out/keytest
  openssl req -x509 -newkey rsa:2048 -nodes -days 30 -keyout ca.key -out ca.crt -subj "/CN=Svitlo test CA" -addext "basicConstraints=critical,CA:TRUE" 2>/dev/null
  openssl req -newkey rsa:2048 -nodes -keyout server.key -out server.csr -subj "/CN=10.0.2.2" 2>/dev/null
  openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 30 -sha256 -extfile <(printf "subjectAltName=IP:10.0.2.2\nextendedKeyUsage=serverAuth") -out server.crt 2>/dev/null
  cat ca.crt >> res/raw/roots.pem
  "$BT/aapt2" compile --dir res -o res.zip
  keytool -genkeypair -keystore tmp.jks -storepass tmppass -keypass tmppass -alias svitlo -keyalg RSA -keysize 2048 -validity 100 -dname "CN=Svitlo test" >/dev/null 2>&1
  for v in old:$((CODE - 1)) new:$CODE; do            # дві версії з однаковим підписом — перевіряємо оновлення «поверх»
    "$BT/aapt2" link -o base.apk -I "$JAR" --manifest ../../AndroidManifest.xml res.zip --min-sdk-version $MIN --target-sdk-version $TARGET --version-code "${v#*:}" --version-name "$NAME" --auto-add-overlay
    zip -q -u -j base.apk ../dex/classes.dex
    "$BT/zipalign" -p -f 4 base.apk aligned.apk
    "$BT/apksigner" sign --ks tmp.jks --ks-pass pass:tmppass --ks-key-alias svitlo --min-sdk-version $MIN --out "keytest-${v%:*}.apk" aligned.apk
  done
  ls -la keytest-*.apk
fi
