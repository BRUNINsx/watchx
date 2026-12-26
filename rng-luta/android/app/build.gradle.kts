import java.util.Properties

plugins { id("com.android.application") }

// A chave de assinatura fica fora do repositório: android/keystore/keystore.properties
val chave = Properties().apply { val f = rootProject.file("keystore/keystore.properties"); if (f.exists()) f.inputStream().use { load(it) } }

android {
    namespace = "com.millaminas.jogo"
    compileSdk = 35
    defaultConfig { applicationId = "com.millaminas.jogo"; minSdk = 26; targetSdk = 35; versionCode = 1; versionName = "3.0" }
    if (chave.isNotEmpty()) signingConfigs.create("release") {
        storeFile = rootProject.file("keystore/" + chave.getProperty("storeFile")); storePassword = chave.getProperty("storePassword")
        keyAlias = chave.getProperty("keyAlias"); keyPassword = chave.getProperty("keyPassword")
    }
    buildTypes { release { if (chave.isNotEmpty()) signingConfig = signingConfigs.getByName("release") } }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    sourceSets["main"].assets.srcDir(layout.buildDirectory.dir("jogo"))
}

// Leva o jogo (a mesma pasta usada no navegador) para dentro do app, trocando os links da internet por arquivos locais.
val levarJogo by tasks.registering(Copy::class) {
    from(rootProject.file("..")) { include("index.html", "ui.css", "data.js", "finais.js", "art.js", "game.js", "ui.js") }
    from("web")
    into(layout.buildDirectory.dir("jogo/www"))
    filteringCharset = "UTF-8"
    filesMatching("index.html") {
        filter { it.replace(Regex("https://fonts\\.googleapis\\.com[^\"]*"), "fonts/fonts.css").replace(Regex("https://cdnjs[^\"]*"), "three.min.js") }
    }
}
tasks.named("preBuild") { dependsOn(levarJogo) }
