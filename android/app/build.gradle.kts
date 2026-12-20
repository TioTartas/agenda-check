import groovy.json.JsonSlurper
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma oficial: si existe android/key.properties (fuera de git), el release se
// firma con la llave oficial; si no, con la de pruebas, para que cualquiera
// pueda clonar y compilar el proyecto.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

// Solo lo que se compila con la dirección de config/supabase.prod.json es la app
// oficial. Todo lo demás se llama "Agenda Check DEV" y se instala aparte, para no
// confundirlas. Si falta el archivo o la dirección, se queda como DEV.
fun esProduccion(): Boolean {
    val archivo = rootProject.file("../config/supabase.prod.json")
    if (!archivo.exists()) return false
    val datos = JsonSlurper().parseText(archivo.readText().removePrefix("\uFEFF")) as Map<*, *>
    val oficial = datos["SUPABASE_URL"] as? String ?: return false
    // Flutter manda cada --dart-define en base64, separados por comas.
    val definidos = (project.findProperty("dart-defines") as String? ?: "")
        .split(",").filter { it.isNotEmpty() }.map { String(Base64.getDecoder().decode(it)) }
    return "SUPABASE_URL=$oficial" in definidos
}
val produccion = esProduccion()

android {
    namespace = "com.agendacheck.app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = if (produccion) "com.agendacheck.app" else "com.agendacheck.app.dev"
        manifestPlaceholders["nombreApp"] = if (produccion) "Agenda Check" else "Agenda Check DEV"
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
        multiDexEnabled = true
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
