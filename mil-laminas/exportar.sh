#!/bin/bash
# Gera o APK assinado. A chave fica fora do git: KEYSTORE_PROPS aponta para um arquivo com storeFile, storePassword, keyAlias e keyPassword.
# Uso: GODOT=/caminho/godot KEYSTORE_PROPS=/caminho/keystore.properties ./exportar.sh [saida.apk]
set -e; cd "$(dirname "$0")"; mkdir -p build; S=$(realpath -m "${1:-build/mil-laminas.apk}")
v() { sed -n "s/^$1=//p" "$KEYSTORE_PROPS" | tr -d '\r'; }
A=$(v storeFile); case "$A" in /*) ;; *) A="$(cd "$(dirname "$KEYSTORE_PROPS")" && pwd)/$(basename "$A")";; esac
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$A" GODOT_ANDROID_KEYSTORE_RELEASE_USER="$(v keyAlias)" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(v storePassword)"
"${GODOT:-godot}" --headless --path . --export-release Android "$S"
