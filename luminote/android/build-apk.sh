#!/usr/bin/env bash
# NoteX — builds the installable Android APK.
#
#   ./build-apk.sh            # release (R8 + signed with the local release key)
#   ./build-apk.sh debug      # debug build (applicationId com.luminote.game.debug)
#
# Steps: web build (../game) → copy dist/ into app/src/main/assets/game/ →
# local.properties → release keystore (created once, gitignored) → Gradle →
# ../dist/NoteX-<version>[-debug].apk → verification summary.
#
# Env overrides: ANDROID_SDK_ROOT/ANDROID_HOME, GRADLE (gradle binary), SKIP_WEB=1.
set -euo pipefail

MODE="${1:-release}"
case "$MODE" in
  release | debug) ;;
  *)
    echo "uso: $0 [release|debug]" >&2
    exit 2
    ;;
esac

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GAME="$(cd "$HERE/../game" && pwd)"
OUT="$HERE/../dist"
ASSETS="$HERE/app/src/main/assets/game"
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/root/android-sdk}}"

step() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
fail() {
  printf '\033[1;31mERRO: %s\033[0m\n' "$*" >&2
  exit 1
}

[ -d "$SDK" ] || fail "Android SDK não encontrado em $SDK (defina ANDROID_SDK_ROOT)"
command -v node >/dev/null || fail "Node.js não encontrado"
VERSION="$(node -p "require('$GAME/package.json').version")"

# ---------------------------------------------------------------- 1. web build
if [ "${SKIP_WEB:-0}" != "1" ]; then
  step "Build do jogo web (v$VERSION)"
  (
    cd "$GAME"
    [ -d node_modules ] || npm ci
    npm run build
  )
fi
[ -f "$GAME/dist/index.html" ] || fail "game/dist/index.html ausente — o build web falhou?"

# ---------------------------------------------------------------- 2. assets
step "Copiando game/dist → app/src/main/assets/game"
rm -rf "$ASSETS"
mkdir -p "$ASSETS"
cp -R "$GAME/dist/." "$ASSETS/"
echo "$(find "$ASSETS" -type f | wc -l) arquivos, $(du -sh "$ASSETS" | cut -f1)"
[ -f "$ASSETS/songs/index.json" ] || echo "AVISO: songs/index.json ausente — o APK não terá músicas." >&2
# optional personal pack (git-ignored game/public/songs-personal, built by tools/personal-pack)
if [ -f "$ASSETS/songs-personal/index.json" ]; then
  echo "pacote pessoal: $(find "$ASSETS/songs-personal" -name song.json | wc -l) músicas, $(du -sh "$ASSETS/songs-personal" | cut -f1)"
fi

# ---------------------------------------------------------------- 3. local.properties
if [ ! -f "$HERE/local.properties" ]; then
  echo "sdk.dir=$SDK" >"$HERE/local.properties"
  echo "local.properties criado (sdk.dir=$SDK)"
fi

# ---------------------------------------------------------------- 4. release keystore
if [ "$MODE" = "release" ] && [ ! -f "$HERE/keystore/keystore.properties" ]; then
  step "Criando chave de assinatura local (keystore/, ignorada pelo git)"
  command -v keytool >/dev/null || fail "keytool (JDK) não encontrado"
  mkdir -p "$HERE/keystore"
  PW="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  keytool -genkeypair -noprompt \
    -keystore "$HERE/keystore/luminote-release.jks" -storetype PKCS12 \
    -alias luminote -keyalg RSA -keysize 4096 -validity 10000 \
    -storepass "$PW" -keypass "$PW" \
    -dname "CN=Luminote, OU=Luminote Sound Lab, O=Luminote, C=BR" >/dev/null
  cat >"$HERE/keystore/keystore.properties" <<EOF
# Chave de assinatura de release do Luminote. NÃO versionar. Faça backup:
# atualizações do app precisam ser assinadas com a MESMA chave.
storeFile=keystore/luminote-release.jks
storePassword=$PW
keyAlias=luminote
keyPassword=$PW
EOF
  chmod 600 "$HERE/keystore/keystore.properties" "$HERE/keystore/luminote-release.jks"
fi

# ---------------------------------------------------------------- 5. gradle
if [ -n "${GRADLE:-}" ]; then
  GRADLE_BIN="$GRADLE"
elif command -v gradle >/dev/null; then
  GRADLE_BIN="gradle"
elif [ -x /opt/gradle/bin/gradle ]; then
  GRADLE_BIN="/opt/gradle/bin/gradle"
else
  GRADLE_BIN="$HERE/gradlew"
fi
TASK="assemble$(tr '[:lower:]' '[:upper:]' <<<"${MODE:0:1}")${MODE:1}"
step "Gradle $TASK ($GRADLE_BIN)"
"$GRADLE_BIN" -p "$HERE" --console=plain "$TASK"

APK="$HERE/app/build/outputs/apk/$MODE/app-$MODE.apk"
[ -f "$APK" ] || fail "APK não gerado: $APK"

mkdir -p "$OUT"
SUFFIX=""
[ "$MODE" = debug ] && SUFFIX="-debug"
NAME="NoteX-$VERSION$SUFFIX.apk"
cp "$APK" "$OUT/$NAME"

# ---------------------------------------------------------------- 6. verification
step "Verificação"
BT="$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)"
"$BT/aapt2" dump badging "$OUT/$NAME" | grep -E "^(package|minSdkVersion|sdkVersion|targetSdkVersion|application-label|launchable-activity|uses-permission|native-code)" || true
"$BT/apksigner" verify --print-certs "$OUT/$NAME" | grep -E "Signer #1 certificate (DN|SHA-256)" || true
"$BT/apksigner" verify "$OUT/$NAME" && echo "assinatura: OK"
unzip -l "$OUT/$NAME" | grep -c "assets/game/" | xargs echo "arquivos em assets/game:"
echo "tamanho: $(du -h "$OUT/$NAME" | cut -f1)  sha256: $(sha256sum "$OUT/$NAME" | cut -c1-16)…"
printf '\n\033[1;32mAPK pronto: %s\033[0m\n' "$(cd "$OUT" && pwd)/$NAME"
echo "Instalar: adb install -r \"$(cd "$OUT" && pwd)/$NAME\""
