plugins {
 id("com.android.application")
 id("org.jetbrains.kotlin.android")
 id("org.jetbrains.kotlin.plugin.compose")
}
val releaseKeystorePath = System.getenv("ANDROID_KEYSTORE_PATH")
android {
 namespace = "com.ellisroot.manager"
 compileSdk = 35
 defaultConfig {
  applicationId = "com.ellisroot.manager"
  minSdk = 31
  targetSdk = 35
  versionCode = 1
  versionName = "0.1.0"
  testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
 }
 signingConfigs {
  if (releaseKeystorePath != null) {
   create("release") {
    storeFile = file(releaseKeystorePath)
    storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
    keyAlias = System.getenv("ANDROID_KEY_ALIAS")
    keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
   }
  }
 }
 buildTypes {
  getByName("debug") { applicationIdSuffix = ""; versionNameSuffix = "-debug" }
  getByName("release") {
   isMinifyEnabled = false
   if (releaseKeystorePath != null) signingConfig = signingConfigs.getByName("release")
  }
 }
 compileOptions {
  sourceCompatibility = JavaVersion.VERSION_17
  targetCompatibility = JavaVersion.VERSION_17
 }
 kotlinOptions { jvmTarget = "17" }
}
dependencies {
 implementation("androidx.core:core-ktx:1.13.1")
 implementation("androidx.activity:activity-compose:1.9.2")
 implementation(platform("androidx.compose:compose-bom:2024.09.00"))
 implementation("androidx.compose.ui:ui")
 implementation("androidx.compose.ui:ui-tooling-preview")
 implementation("androidx.compose.material3:material3")
 implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.6")
 implementation("androidx.documentfile:documentfile:1.0.1")
 debugImplementation("androidx.compose.ui:ui-tooling")
 testImplementation("junit:junit:4.13.2")
}
