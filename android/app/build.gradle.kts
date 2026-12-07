import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val teamSigningFile = rootProject.file("team-signing/signing.properties")
val teamSigning = Properties()
if (!teamSigningFile.isFile) {
    throw GradleException("CampusFix development signing is missing. Restore android/team-signing from the complete project. See read me.txt.")
}
teamSigningFile.inputStream().use { teamSigning.load(it) }
val teamKeyStore = rootProject.file("team-signing/team-debug.p12")
if (!teamKeyStore.isFile) throw GradleException("Missing android/team-signing/team-debug.p12")

android {
    namespace = "my.edu.tarc.campusfix"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "my.edu.tarc.campusfix"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        getByName("debug") {
            storeFile = teamKeyStore
            storeType = "PKCS12"
            storePassword = teamSigning.getProperty("storePassword")
            keyAlias = teamSigning.getProperty("keyAlias")
            keyPassword = teamSigning.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
