import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing lives in android/key.properties (gitignored).
// Template: android/key.properties.example — see RELEASE.md.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) load(FileInputStream(file))
}
val hasReleaseKeystore = keystoreProperties.containsKey("storeFile")

android {
    // The application ID is final (RELEASE.md); changing it after the first store upload isn't possible.
    namespace = "com.engleazia.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications schedules with java.time on older Androids.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.engleazia.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            // Without key.properties, a release APK falls back to the debug key so
            // `flutter run --release` works locally; the app bundle stops (below).
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

// The store's bundle is never signed with the debug key: it would only be refused at upload.
gradle.taskGraph.whenReady {
    if (!hasReleaseKeystore && allTasks.any { it.name == "bundleRelease" }) {
        throw GradleException(
            "A release app bundle needs android/key.properties with the upload key (RELEASE.md).",
        )
    }
}

flutter {
    source = "../.."
}

// Mock mode's files (assets/mock/: its fake answers, pictures and clips) are only for mock
// mode (env/mock.json, APP_ENV=mock): every other build leaves them out of the app.
val dartDefines: List<String> =
    (findProperty("dart-defines") as String?)
        ?.split(",")
        ?.filter { it.isNotEmpty() }
        ?.map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
        .orEmpty()
if ("APP_ENV=mock" !in dartDefines) {
    tasks.withType<Copy>()
        .matching { it.name.startsWith("copyFlutterAssets") }
        .configureEach { exclude("flutter_assets/assets/mock/**") }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
