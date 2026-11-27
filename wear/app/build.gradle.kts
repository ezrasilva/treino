plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "com.esdras.treino.wear"
    compileSdk = 37

    defaultConfig {
        // MESMO applicationId do app do celular: é o que faz o Data Layer do Wear OS
        // reconhecer os dois apps como um par (mensagens e dados entre eles).
        applicationId = "com.esdras.treino"
        minSdk = 30 // Wear OS 3
        targetSdk = 36
        versionCode = 1
        versionName = "0.5.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        buildConfig = true
    }

    buildTypes {
        debug {
            // Descanso curto para testar no aparelho.
            buildConfigField("int", "REST_SECONDS", "20")
        }
        release {
            buildConfigField("int", "REST_SECONDS", "90")
            isMinifyEnabled = false
            // Assinado com a chave de debug, como o app do celular (uso pessoal).
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    testOptions {
        unitTests.isReturnDefaultValues = true
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.11.01"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.animation:animation")
    implementation("androidx.activity:activity-compose:1.13.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.11.1")
    // Wear Compose: texto curvo (CurvedLayout) para acompanhar a borda redonda.
    implementation("androidx.wear.compose:compose-foundation:1.7.2")

    // Data Layer: envia as séries ao celular e recebe o plano e as confirmações.
    // Exceção declarada ao "open source" no SPEC (Play Services).
    implementation("com.google.android.gms:play-services-wearable:20.0.1")

    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20250517")

    androidTestImplementation("androidx.test.ext:junit:1.3.0")
    androidTestImplementation("androidx.test:runner:1.7.0")
    androidTestImplementation("androidx.test:core:1.7.0")
}
