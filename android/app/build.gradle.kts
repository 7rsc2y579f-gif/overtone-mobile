import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins { id("com.android.application"); id("org.jetbrains.kotlin.android"); id("org.jetbrains.kotlin.plugin.compose") }

android {
    namespace = "app.overtone"
    compileSdk = 36
    defaultConfig {
        applicationId = "app.overtone"
        minSdk = 26
        targetSdk = 36
        // uma versão só pra mudar; nas fotos sai também uma de mentira, mais nova, pra provar a troca
        val v = (project.findProperty("versao") as String?) ?: "2.1.1"
        versionName = v; versionCode = v.split(".").map { it.toInt() }.let { it[0] * 1_000_000 + it[1] * 1000 + it[2] }
    }
    androidResources { localeFilters += listOf("en", "pt") }
    // a chave que assina nunca fica aqui: sem ela, sai com a de testes
    val chave = System.getenv("OV_CHAVE") ?: ""
    signingConfigs { if (chave.isNotEmpty()) create("minha") { storeFile = file(chave); storePassword = System.getenv("OV_SENHA"); keyAlias = "overtone"; keyPassword = System.getenv("OV_SENHA") } }
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            signingConfig = if (chave.isNotEmpty()) signingConfigs.getByName("minha") else signingConfigs.getByName("debug")
        }
    }
    // o emulador das fotos usa x86_64; o app que sai é só do celular
    val qual = (project.findProperty("abi") as String?) ?: "arm64-v8a"
    splits { abi { isEnable = true; reset(); include(*qual.split(",").toTypedArray()); isUniversalApk = false } }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    buildFeatures { compose = true }
    packaging { resources { excludes += listOf("META-INF/{AL2.0,LGPL2.1}", "META-INF/*.version", "kotlin/**", "DebugProbesKt.bin") } }
    lint { checkReleaseBuilds = false; abortOnError = false }
}
kotlin { compilerOptions { jvmTarget.set(JvmTarget.JVM_17); optIn.addAll("androidx.compose.material3.ExperimentalMaterial3Api", "androidx.compose.foundation.ExperimentalFoundationApi", "androidx.compose.foundation.layout.ExperimentalLayoutApi", "androidx.media3.common.util.UnstableApi", "kotlinx.coroutines.ExperimentalCoroutinesApi", "androidx.compose.ui.text.ExperimentalTextApi") } }

dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.10.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.11.0")
    implementation("androidx.core:core-ktx:1.17.0")
    implementation("androidx.media3:media3-exoplayer:1.8.0")
    implementation("androidx.media3:media3-session:1.8.0")
    implementation("androidx.media3:media3-datasource:1.8.0")
    implementation("androidx.media3:media3-database:1.8.0")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")
}
