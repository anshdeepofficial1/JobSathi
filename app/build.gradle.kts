plugins {
 id("com.android.application")
 id("org.jetbrains.kotlin.android")
 id("org.jetbrains.kotlin.plugin.compose")
}
android {
 namespace = "com.jobsathi.app"
 compileSdk = 35
 defaultConfig { applicationId = "com.jobsathi.app"; minSdk = 26; targetSdk = 35; versionCode = 1; versionName = "1.0.0" }
 buildFeatures { compose = true }
 compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
 kotlinOptions { jvmTarget = "17" }
 signingConfigs { create("distribution") { storeFile = file(System.getenv("JOBSATHI_KEYSTORE") ?: "release.jks"); storePassword = System.getenv("JOBSATHI_STORE_PASSWORD") ?: "jobsathi-local"; keyAlias = "jobsathi"; keyPassword = System.getenv("JOBSATHI_KEY_PASSWORD") ?: "jobsathi-local" } }
 buildTypes { release { signingConfig = signingConfigs.getByName("distribution"); isMinifyEnabled = false } }
}
dependencies {
 implementation(platform("androidx.compose:compose-bom:2024.12.01"))
 implementation("androidx.activity:activity-compose:1.10.0")
 implementation("androidx.compose.material3:material3")
 implementation("androidx.compose.material:material-icons-extended")
 implementation("androidx.work:work-runtime-ktx:2.10.0")
 implementation("org.jsoup:jsoup:1.18.3")
}
