import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing (Flutter's documented setup): the upload key is described by
// android/key.properties, which is git-ignored together with the keystore (hard
// rule 6). Without it a release build is signed with the debug key, which is
// good enough for local testing and which Google Play and every store reject;
// tool/build/build_release.ps1 refuses to build for production without it.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.thanawia.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The production application ID (owner decision, 3 Dec 2026). Debug builds
        // and development release builds get a suffix (below), so a development
        // build can never replace or share data with the production app.
        applicationId = "com.thanawia.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        debug {
            // Always the development identity: com.thanawia.app.dev
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appName"] = "Thanawia Dev"
        }
        release {
            // Production by default. tool/build/build_release.ps1 sets
            // THANAWIA_APP_ID_SUFFIX=.dev for a development-environment release
            // build, so even that build installs beside, not over, the real app.
            val suffix = System.getenv("THANAWIA_APP_ID_SUFFIX") ?: ""
            if (suffix.isNotEmpty()) {
                applicationIdSuffix = suffix
                manifestPlaceholders["appName"] = "Thanawia Dev"
            } else {
                manifestPlaceholders["appName"] = "Thanawia"
            }
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
