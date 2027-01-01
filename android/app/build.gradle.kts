import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.adhkari.android"
    // flutter_local_notifications needs a newer SDK than Flutter's default.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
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

    // The Firebase project of push, one file for the app and this build. Without
    // values the build is the same, and the app has no push.
    val firebase = Properties().apply {
        val file = rootProject.projectDir.parentFile.resolve("assets/config/firebase.properties")
        if (file.exists()) file.inputStream().use { load(it) }
    }
    // What the google-services plugin would make, so that a push can arrive while
    // the app is closed.
    fun com.android.build.api.dsl.ApplicationProductFlavor.firebaseApp(name: String) {
        val values = mapOf(
            "project_id" to firebase.getProperty("projectId"),
            "gcm_defaultSenderId" to firebase.getProperty("senderId"),
            "google_api_key" to firebase.getProperty("$name.apiKey"),
            "google_app_id" to firebase.getProperty("$name.appId"),
        )
        if (values.values.any { it.isNullOrBlank() }) return
        values.forEach { (key, value) -> resValue("string", key, value!!) }
    }

    flavorDimensions += "content"
    productFlavors {
        // Shows content that is still waiting for review.
        create("dev") {
            dimension = "content"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "أذكاري")
            firebaseApp("androidDev")
        }
        // Ships approved content only.
        create("prod") {
            dimension = "content"
            resValue("string", "app_name", "أذكاري")
            firebaseApp("android")
        }
    }

    buildFeatures {
        resValues = true
    }

    val keyProperties = rootProject.file("key.properties")
    if (keyProperties.exists()) {
        val key = Properties().apply { keyProperties.inputStream().use { load(it) } }
        signingConfigs.create("upload") {
            storeFile = file(key.getProperty("storeFile"))
            storePassword = key.getProperty("storePassword")
            keyAlias = key.getProperty("keyAlias")
            keyPassword = key.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            // Without key.properties the build is signed with the debug key. It can be
            // installed for testing, and the store rejects it. See docs/RELEASE.md.
            signingConfig = signingConfigs.findByName("upload") ?: signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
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
// On Windows the command is a batch file.
val dart = if (System.getProperty("os.name").startsWith("Windows")) "dart.bat" else "dart"
listOf("dev", "prod").forEach { flavor ->
    val bundleContent = tasks.register<Exec>("bundleContent${flavor.replaceFirstChar(Char::uppercase)}") {
        workingDir = rootProject.projectDir.parentFile
        commandLine("$flutterSdk/bin/$dart", "run", "tool/bundle_content.dart", flavor)
    }
    tasks.matching { it.name.startsWith("compileFlutterBuild${flavor.replaceFirstChar(Char::uppercase)}") }
        .configureEach { dependsOn(bundleContent) }
}
