plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "et.wollonet.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // A real application id. com.example.* is rejected by Play Store and
        // confuses Nothing/Android's installer when two builds both claim it.
        applicationId = "et.wollonet.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // A release keystore, read from the environment so the passwords and the
    // .jks never enter the repo. When the variables are absent (a fresh clone,
    // CI without secrets) the build still works and falls back to debug signing,
    // which is honest: an unsigned-by-us build should not look official.
    signingConfigs {
        create("release") {
            val ksPath = System.getenv("WOLLONET_KEYSTORE") ?: ""
            if (ksPath.isNotEmpty() && file(ksPath).exists()) {
                storeFile = file(ksPath)
                storePassword = System.getenv("WOLLONET_STOREPASS") ?: ""
                keyAlias = System.getenv("WOLLONET_KEYALIAS") ?: "wollonet"
                keyPassword = System.getenv("WOLLONET_KEYPASS") ?: ""
            }
        }
    }

    buildTypes {
        release {
            val ksPath = System.getenv("WOLLONET_KEYSTORE") ?: ""
            signingConfig = if (ksPath.isNotEmpty() && file(ksPath).exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}
