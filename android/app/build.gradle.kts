import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Upload-key signing config. `android/key.properties` is gitignored; create it
// from `key.properties.example` and point storeFile at your local upload-keystore.jks.
// If the file is missing (e.g. a fresh clone), release builds fall back to the
// debug keystore so `flutter run --release` still works locally — but Play
// Store uploads MUST use the real upload key.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasUploadKeystore = keystorePropertiesFile.exists()
if (hasUploadKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.agri.thai.agrithai"
    // Pinned explicitly (not flutter.compileSdkVersion / flutter.ndkVersion) so a
    // Flutter SDK upgrade cannot silently change what we ship. Bump intentionally.
    // Play requires targetSdk = 36 for new apps and updates after Aug 31, 2026
    // (https://developer.android.com/google/play/requirements/target-sdk).
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.agri.thai.agrithai"
        // minSdk 24 = Android 7.0 (Nougat, 2016) — covers ~96% of active Android
        // devices and is required by image_picker / a few Firebase plugins.
        // Lower carefully: many AndroidX libraries no longer support API < 21.
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasUploadKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                val storeFilePath = keystoreProperties["storeFile"] as String?
                if (storeFilePath != null) {
                    storeFile = file(storeFilePath)
                }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasUploadKeystore) {
                signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "WARNING: android/key.properties not found; release build is signed " +
                        "with the DEBUG key. Generate an upload keystore before publishing to Play."
                )
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}
