# Build, assinatura e entrega

## Ferramentas (versões usadas e testadas)

| Ferramenta | Versão |
|---|---|
| Node.js | 22 (mínimo 20) |
| TypeScript / Vite / Vitest | 5.9 / 6.4 / 2.1 (só devDependencies) |
| JDK | 21 (o código compila para Java 17) |
| Gradle | 8.14.3 (`/opt/gradle/bin/gradle`, `gradle` no PATH ou `./gradlew`) |
| Android Gradle Plugin / Kotlin | 8.13.2 / 2.2.21 |
| Android SDK | platform `android-35`, build-tools `35.0.0` |
| AndroidX | core-ktx 1.15.0, activity-ktx 1.9.3, webkit 1.12.1 |
| App | `com.luminote.game`, minSdk 26, target/compile 35, versionName lido de `game/package.json` |

Repositórios Maven: `google()`, o espelho `maven-central.storage-download.googleapis.com/maven2` e `mavenCentral()`, configurados em `android/settings.gradle.kts`. O projeto Android é independente do app WatchX da raiz do repositório.

## Web

```bash
cd luminote/game
npm ci                 # ou npm install
npm run build          # tsc --noEmit + vite build → dist/
npm run smoke          # build + Chromium + capturas em e2e/out/ (falha com erros no console)
```

`vite.config.ts` usa `base: "./"`, então o mesmo `dist/` funciona em qualquer subcaminho: `vite preview`, `file://`, o WebViewAssetLoader (`https://appassets.androidplatform.net/assets/game/`) e uma futura casca desktop. A versão e a hora do build entram como `__APP_VERSION__` e `__BUILD_TIME__`, e podem ser lidas em `window.__luminote.version`.

## APK

```bash
cd luminote/android
./build-apk.sh           # release
./build-apk.sh debug     # debug (com.luminote.game.debug, sufixo -debug)
SKIP_WEB=1 ./build-apk.sh  # reaproveita o game/dist existente
```

O script executa, nesta ordem:

1. `npm run build` em `../game`, exceto com `SKIP_WEB=1`.
2. Apaga `app/src/main/assets/game/` e copia `game/dist/` para lá.
3. Cria `local.properties` (`sdk.dir=$ANDROID_SDK_ROOT`, padrão `/root/android-sdk`) se ele não existir.
4. Só em release, e só se ainda não existir: cria `keystore/luminote-release.jks` (PKCS12, RSA 4096, 10 000 dias) e `keystore/keystore.properties` com uma senha aleatória.
5. Roda o Gradle com `assembleRelease` (R8 e encolhimento de recursos ligados) ou `assembleDebug`.
6. Copia o APK para `luminote/dist/Luminote-<versão>[-debug].apk` e mostra `aapt2 dump badging`, `apksigner verify --print-certs`, o número de arquivos em `assets/game/`, o tamanho e o SHA-256.

Instalação: `adb install -r luminote/dist/Luminote-0.1.0.apk`. Para trocar entre a assinatura debug e a release, desinstale antes.

### Assinatura

- `android/keystore/` está no `.gitignore` e **nunca deve ser versionado**. Faça backup do `.jks` e do `.properties`: as atualizações precisam da mesma chave.
- Para usar uma chave própria, crie `android/keystore/keystore.properties` com `storeFile` (relativo a `android/`), `storePassword`, `keyAlias` e `keyPassword` antes de rodar o script.
- Se não houver `keystore.properties`, a build release é assinada com a chave debug. Ela instala, mas não serve para publicar.
- Para publicar na Play Store, use `./gradlew bundleRelease` (AAB) com Play App Signing.

### Verificação estática feita (sem emulador; o container não tem KVM)

- O `aapt2 dump badging` mostra `com.luminote.game`, `versionName 0.1.0`, minSdk 26, targetSdk 35, o label "Luminote", a activity `MainActivity` e as permissões `VIBRATE` e `screen.landscape`.
- O `apksigner verify` passa no esquema v2. O certificado é `CN=Luminote, OU=Luminote Sound Lab`.
- `dexdump`: R8 manteve os 9 métodos de `LuminoteBridge` com a anotação `@JavascriptInterface` em tempo de execução.
- O `dist/` foi servido sob `/assets/game/` (o mesmo caminho do WebViewAssetLoader) no Chromium, com um `LuminoteNative` simulado. O app sobe como `kind: "android"`, escolhe os modos de tela (bateria → 60, máximo → 0 = maior, alvo 90 → 90), vibra com amplitude, salva arquivos, lê energia e temperatura e trata o botão voltar.

Ainda falta testar num aparelho real: toque, latência de áudio, troca real de taxa de atualização, imersivo e recortes de tela.

## Casca Android: o que ela faz

`app/src/main/java/com/luminote/game/`:

- **`MainActivity`**: uma única Activity em `sensorLandscape`, tela cheia imersiva (`BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE`), edge-to-edge e recorte de tela `shortEdges`. As faixas inferiores das bordas laterais ficam excluídas do gesto de voltar (até 200 dp). Fundo escuro antes do primeiro quadro, também no splash do Android 12+. O WebView tem prioridade de renderer `IMPORTANT`, JS e DOM storage ligados, `mediaPlaybackRequiresUserGesture=false`, acesso a arquivos e content desligado, sem zoom e com textZoom 100. Seletor de arquivos via `onShowFileChooser`. O botão voltar chama `window.__luminoteBack()` e só fecha o app se o jogo não tratar. No ciclo de vida, `onPause` avisa o JS (`__luminoteLifecycle('pause')`) e depois roda `webView.onPause()`; os timers pausam em `onStop`. Quando o renderer cai, a Activity é recriada.
- **Foco de áudio** (`USAGE_GAME`): ao perder o foco (chamada, outro app), o jogo pausa e o `AudioContext` é suspenso.
- **`GameAssetsHandler`**: serve `assets/game/` com MIME explícito (módulos JS precisam de `text/javascript`; também cobre woff2, ogg e lnchart) e responde 404 de verdade.
- **`LuminoteBridge`** (`window.LuminoteNative`): `getDisplayInfo`, `setPreferredRefreshRate` (só modos de mesma resolução; escolhe a maior taxa ≤ pedido, e 0 = a maior), `vibrate` (amplitude quando disponível), `setKeepScreenOn`, `saveFile` (MediaStore em Downloads/Luminote no API 29+, pasta externa do app antes disso), `exitApp`, `getPowerInfo` (bateria, carregando, `powerSave`, estado térmico, margem térmica), `getAudioInfo` (taxa de amostragem, frames por buffer, baixa latência, pro audio) e `getAppInfo`.

Ícone: ícone adaptativo vetorial provisório (anel de nota sobre a linha de acerto, com camada monocromática para Android 13+). Quando o design entregar a arte final, substitua `res/drawable/ic_launcher_*.xml`, ou troque por PNGs em `mipmap-*`.

## Solução de problemas

| Sintoma | Causa e solução |
|---|---|
| `SDK location not found` | Defina `ANDROID_SDK_ROOT` ou apague `android/local.properties` e rode o script de novo. |
| `Failed to find Build Tools` / `platform android-35` | `sdkmanager --sdk_root=$ANDROID_SDK_ROOT "platforms;android-35" "build-tools;35.0.0"` |
| O Gradle não baixa dependências | Confira o proxy e o espelho Maven em `settings.gradle.kts`. O `./gradlew` precisa acessar `services.gradle.org`; sem acesso, use `GRADLE=/caminho/gradle`. |
| `npm run build` falha no `tsc` | É erro de tipos em algum módulo. Corrija, ou gere só o bundle com `npx vite build` e rode `SKIP_WEB=1 ./build-apk.sh`. |
| Tela preta no app | `adb logcat -s LuminoteJS Luminote LuminoteBridge chromium`. No debug, depure em `chrome://inspect` (WebView depurável). |
| "AVISO: songs/index.json ausente" | O `game/public/songs/` está vazio, então o APK não terá músicas. |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | A assinatura mudou: `adb uninstall com.luminote.game`. |
| O app fica em 60 Hz numa tela de 120 Hz | Confira o modo de desempenho e o alvo de FPS. O modo Bateria pede 60 Hz de propósito. Veja o painel de diagnóstico ("Tela … [60/90/120]"). |

## Futuro: versão Windows

O jogo inteiro está em `game/dist` (HTML, JS e WebGL2, sem dependências nativas). Para a versão de PC, basta uma nova casca:

- **Tauri 2**: executável pequeno (WebView2 no Windows) e plugins em Rust. É a opção preferida pelo tamanho. **Electron**: Chromium embutido e idêntico ao Android WebView e aos testes, ao custo de mais de 100 MB.
- A casca serve `game/dist` por um protocolo próprio (`tauri://` ou `app://`; a base relativa já funciona) e expõe uma ponte equivalente a `LuminoteNative`. Em `src/app/platform.ts`, `kind` vira `"desktop"` (o user agent `Electron`/`Tauri` já é detectado) e precisa de:
  - `setPreferredRefreshRate`: sem troca de modo; o ritmo fica no rAF/vsync. No Electron dá para usar `app.commandLine.appendSwitch('disable-frame-rate-limit')` e pular ticks no JS.
  - `saveFile`: diálogo nativo de salvar. `exit()`: fechar a janela. `vibrate`: no-op ou vibração do gamepad.
  - Tela cheia e sem bordas, F11, e manter a tela ligada (`powerSaveBlocker`).
- O que já funciona no PC: teclado (`D F J K` / `S D F J K L`, `Esc` = voltar), mouse, redimensionamento (`renderer.resize()`), diagnóstico e modos de desempenho (o modo "Máximo" usa a taxa do monitor).
- O que mudar: o layout de UI para monitores 16:9 e ultrawide (o CSS já é responsivo), a opção de resolução interna e o suporte a gamepad (Gamepad API no `PlayController`).
- Build: um `desktop/` irmão de `android/`, com o próprio script (`npm run build` → copiar `dist` → `tauri build`).
