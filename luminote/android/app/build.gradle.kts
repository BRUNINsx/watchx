import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

// Release signing: luminote/android/keystore/keystore.properties (created by build-apk.sh, gitignored).
val keyProps = Properties().apply {
    val f = rootProject.file("keystore/keystore.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

// Single source of truth for the version: luminote/game/package.json.
val gameVersion: String = run {
    val pkg = rootProject.file("../game/package.json")
    val m = if (pkg.exists()) Regex("\"version\"\\s*:\\s*\"([^\"]+)\"").find(pkg.readText()) else null
    m?.groupValues?.get(1) ?: "0.1.0"
}

android {
    namespace = "com.luminote.game"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.luminote.game"
        minSdk = 26
        targetSdk = 35
        versionCode = 3
        versionName = gameVersion
    }

    signingConfigs {
        if (keyProps.isNotEmpty()) {
            create("release") {
                storeFile = rootProject.file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            signingConfig = if (keyProps.isNotEmpty()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
        debug {
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-debug"
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { buildConfig = true }

    // Audio/images/fonts are already compressed; storing them uncompressed lets the
    // WebView stream them straight from the APK.
    androidResources {
        noCompress += listOf("ogg", "mp3", "webp", "png", "jpg", "woff2")
    }

    packaging {
        resources.excludes += setOf("/META-INF/{AL2.0,LGPL2.1}", "META-INF/versions/9/OSGI-INF/MANIFEST.MF")
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.activity:activity-ktx:1.9.3")
    implementation("androidx.webkit:webkit:1.12.1")
}
