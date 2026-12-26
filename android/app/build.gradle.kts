import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The values from splitlr.config.json, which Flutter hands over encoded.
val config: Map<String, String> =
    (project.findProperty("dart-defines") as String?)
        .orEmpty()
        .split(",")
        .filter { it.isNotEmpty() }
        .map { String(Base64.getDecoder().decode(it)) }
        .associate { it.substringBefore("=") to it.substringAfter("=") }

fun setting(name: String) = config[name].orEmpty()

// Without key.properties the app is signed with the debug key, which is fine
// for trying it but can't update a copy signed with the real one.
val signing = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

android {
    namespace = "app.splitlr.mobile"
    compileSdk = 37 // The notifications plugin needs at least this.
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        applicationId = "app.splitlr.mobile"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        val project = setting("FIREBASE_PROJECT_ID")
        manifestPlaceholders["linkHost"] =
            setting("WEB_ORIGIN").substringAfter("://").trimEnd('/')
                .ifEmpty { if (project.isEmpty()) "splitlr.invalid" else "$project.web.app" }

        // Lets Android show a friend's notification when the app isn't running.
        if (setting("FIREBASE_ANDROID_APP_ID").isNotEmpty()) {
            resValue("string", "google_app_id", setting("FIREBASE_ANDROID_APP_ID"))
            resValue("string", "google_api_key", setting("FIREBASE_ANDROID_API_KEY"))
            resValue("string", "gcm_defaultSenderId", setting("FIREBASE_SENDER_ID"))
            resValue("string", "project_id", project)
        }
    }

    signingConfigs {
        if (signing.isNotEmpty()) {
            create("release") {
                keyAlias = signing.getProperty("keyAlias")
                keyPassword = signing.getProperty("keyPassword")
                storeFile = rootProject.file(signing.getProperty("storeFile"))
                storePassword = signing.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
    implementation("androidx.appcompat:appcompat:1.7.1")
}

flutter {
    source = "../.."
}
