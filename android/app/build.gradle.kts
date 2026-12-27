import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.adhkari.android"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.adhkari.android"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "content"
    productFlavors {
        // Shows content that is still waiting for review.
        create("dev") {
            dimension = "content"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "أذكاري (تجريبي)")
        }
        // Ships approved content only.
        create("prod") {
            dimension = "content"
            resValue("string", "app_name", "أذكاري")
        }
    }

    buildFeatures {
        resValues = true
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

// Regenerates the content asset before Flutter collects assets. For "prod" this
// fails the build when there is no approved content or a content rule is broken.
val flutterSdk = Properties().run {
    rootProject.file("local.properties").inputStream().use { load(it) }
    getProperty("flutter.sdk")
}
listOf("dev", "prod").forEach { flavor ->
    val bundleContent = tasks.register<Exec>("bundleContent${flavor.replaceFirstChar(Char::uppercase)}") {
        workingDir = rootProject.projectDir.parentFile
        commandLine("$flutterSdk/bin/dart", "run", "tool/bundle_content.dart", flavor)
    }
    tasks.matching { it.name.startsWith("compileFlutterBuild${flavor.replaceFirstChar(Char::uppercase)}") }
        .configureEach { dependsOn(bundleContent) }
}
