#!/usr/bin/env bash
# Gera e assina o APK. Uso: tools/apk.sh [x86]  (x86: versão extra para o emulador)
# A chave fica em keystore/ (fora do Git). Na primeira vez ela é criada; guarde a
# pasta: sem a mesma chave o celular não aceita a atualização por cima.
set -euo pipefail
cd "$(dirname "$0")/.."
chave=keystore/autoescola.p12
if [ ! -f "$chave" ]; then
	mkdir -p keystore
	head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' > keystore/senha.txt
	keytool -genkeypair -keystore "$chave" -storetype PKCS12 -alias autoescola -keyalg RSA -keysize 3072 -validity 12000 \
		-storepass:file keystore/senha.txt -dname "CN=Autoescola 3D" 2>/dev/null
	echo "Chave nova criada em keystore/."
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/$chave"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=autoescola
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat keystore/senha.txt)"; export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
mkdir -p build
saida=build/autoescola3d.apk
presets=$(cat export_presets.cfg)
if [ "${1:-}" = x86 ]; then
	saida=build/autoescola3d-emulador.apk
	trap 'printf "%s\n" "$presets" > export_presets.cfg' EXIT
	sed -i 's#architectures/x86_64=false#architectures/x86_64=true#; s#architectures/arm\(.*\)=true#architectures/arm\1=false#' export_presets.cfg
fi
rm -f "$saida"                    # Se a geração falhar, não sobra um APK velho com cara de novo.
godot --headless --path . --export-release Android "$saida" 2>&1 | grep -E "ERROR|WARN.*export|Signing|DONE" | sort -u | head -20 || true
ls -la "$saida"
