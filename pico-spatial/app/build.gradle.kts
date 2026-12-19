plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.serialization)
    alias(libs.plugins.compose.compiler)
}

val skipEditorAsset = providers.gradleProperty("skipEditorAsset")
    .map { it.equals("true", ignoreCase = true) }
    .getOrElse(true)

val enableSpatialMlVst = providers.gradleProperty("enableSpatialMlVst")
    .map { it.equals("true", ignoreCase = true) }
    .getOrElse(false)

android {
    namespace = "com.jacolee.goldenmountain.spatial"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.jacolee.goldenmountain.spatial"
        minSdk = 31
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0-alpha"

        ndk {
            abiFilters += "arm64-v8a"
        }

        buildConfigField("boolean", "HAS_EDITOR_BUNDLE", (!skipEditorAsset).toString())
        buildConfigField("boolean", "ENABLE_SPATIAL_ML_VST", enableSpatialMlVst.toString())
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    androidResources {
        // Keep spatial bundles, 3D models, textures, and SpatialML payloads uncompressed for mmap loading.
        noCompress += listOf(".bundle", ".glb", ".ktx", ".usdz", ".gltf", ".json", ".tflite")
    }
}

dependencies {
    implementation(platform(libs.pico.spatial.bom))
    implementation(libs.pico.spatial.core)
    implementation(libs.pico.spatial.ui.platform)
    implementation(libs.pico.spatial.ui.foundation)
    implementation(libs.pico.spatial.ui.design)
    implementation(libs.pico.spatial.sense)
    implementation(libs.pico.spatial.tracking)

    if (enableSpatialMlVst) {
        implementation(libs.pico.spatial.ml.securemr)
        implementation(libs.pico.spatial.ml.readback)
    }

    if (!skipEditorAsset) {
        implementation(project(":editor-asset"))
    }

    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.kotlinx.serialization.json)

    testImplementation(libs.junit)
}

configurations.all {
    resolutionStrategy {
        // PICO Spatial UI 2.2.3 (SDK 6.3.4) bundles forked androidx.compose.* classes.
        exclude("androidx.compose.ui", "ui")
        exclude("androidx.compose.ui", "ui-graphics")
        exclude("androidx.compose.ui", "ui-text")
        exclude("androidx.compose.foundation", "foundation")
    }
}
