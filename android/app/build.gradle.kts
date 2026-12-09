import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingProperties = Properties()
val signingPropertiesFile = rootProject.file("key.properties")
if (signingPropertiesFile.exists()) {
    signingPropertiesFile.inputStream().use { signingProperties.load(it) }
}

val releaseBuildRequested =
    gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }
if (releaseBuildRequested) {
    if (!signingPropertiesFile.isFile) {
        throw GradleException(
            "Release signing is not configured. Create android/key.properties using android/key.properties.example.",
        )
    }

    val requiredSigningProperties =
        listOf("storePassword", "keyPassword", "keyAlias", "storeFile")
    val missingSigningProperties =
        requiredSigningProperties.filter {
            signingProperties.getProperty(it).isNullOrBlank()
        }
    if (missingSigningProperties.isNotEmpty()) {
        throw GradleException(
            "Missing ${missingSigningProperties.joinToString()} in android/key.properties.",
        )
    }

    val uploadKeystore = rootProject.file(signingProperties.getProperty("storeFile"))
    if (!uploadKeystore.isFile) {
        throw GradleException("Upload keystore not found: ${uploadKeystore.path}")
    }
}

android {
    namespace = "com.lungallabs.onemore"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.lungallabs.onemore"
        manifestPlaceholders["admobApplicationId"] = "ca-app-pub-3940256099942544~3347511713"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            val storeFilePath = signingProperties.getProperty("storeFile")
            if (storeFilePath != null) {
                storeFile = rootProject.file(storeFilePath)
                storePassword = signingProperties.getProperty("storePassword")
                keyAlias = signingProperties.getProperty("keyAlias")
                keyPassword = signingProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            manifestPlaceholders["admobApplicationId"] = "ca-app-pub-9822768977641107~5005810741"
        }
    }
}

flutter {
    source = "../.."
}
