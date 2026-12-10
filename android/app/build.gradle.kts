import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing (see CLAUDE.md "Release signing"). DONKAP_KEY_PROPERTIES
// can point at another key.properties, e.g. on a build machine.
val keystoreProperties = Properties()
val keystorePropertiesFile = System.getenv("DONKAP_KEY_PROPERTIES")
    ?.let { file(it) } ?: rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
val releaseSigningReady = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
    .all { !keystoreProperties.getProperty(it).isNullOrBlank() } &&
    keystoreProperties.getProperty("storeFile")?.let { rootProject.file(it).exists() || file(it).exists() } == true
// Only for local experiments: an APK signed with debug keys cannot update a
// shop's installed app, so it must never be distributed.
val allowDebugRelease = System.getenv("DONKAP_ALLOW_DEBUG_SIGNED_RELEASE") == "1"

gradle.taskGraph.whenReady {
    val buildsRelease = allTasks.any { it.name.contains("Release") && it.project.name == "app" }
    if (buildsRelease && !releaseSigningReady && !allowDebugRelease) {
        throw GradleException(
            "Release signing is not configured: ${keystorePropertiesFile.path} is missing or incomplete, " +
            "or its storeFile does not exist. Refusing to sign a release with debug keys. " +
            "Set DONKAP_ALLOW_DEBUG_SIGNED_RELEASE=1 only for a local, non-distributed test build."
        )
    }
}

android {
    namespace = "id.donkap.pos"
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
        applicationId = "id.donkap.pos"
        minSdk = "23".toInt()
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseSigningReady)
                signingConfigs.getByName("release")
            else
                signingConfigs.getByName("debug") // reached only with the explicit override
        }
    }
}

flutter {
    source = "../.."
}
