plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.cimhans_care"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Placeholder until CIMHANS confirms the application id and the publisher account (open
        // question in docs/08-milestones.md, M01-B). Changing it later makes a different app.
        applicationId = "com.example.cimhans_care"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // resValue below needs this; recent Android Gradle Plugin versions turn it off by default.
    buildFeatures {
        resValues = true
    }

    // dev, staging and prod install side by side (docs/08-milestones.md, B1). Build with
    // --flavor <env> --dart-define-from-file=config/<env>.json; the app refuses to start when the
    // two differ. Only dev may use plain HTTP, and only to the local API (see src/dev/).
    flavorDimensions += "environment"
    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
            resValue("string", "app_name", "CIMHANS Care Dev")
        }
        create("staging") {
            dimension = "environment"
            applicationIdSuffix = ".staging"
            versionNameSuffix = "-staging"
            resValue("string", "app_name", "CIMHANS Care Staging")
        }
        create("prod") {
            dimension = "environment"
            resValue("string", "app_name", "CIMHANS Care")
        }
    }

    buildTypes {
        release {
            // No release signing key exists yet (M10). Release builds are signed with the debug
            // key so that they can be tested; they must not be distributed. Never commit keys.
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
