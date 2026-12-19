plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.flutter_application_2"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.flutter_application_2"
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
        // معندناش ndk abiFilters هنا عن قصد: الـCI بيبني بـ--split-per-abi،
        // وجرادل بيرفض الاتنين مع بعض (Conflicting configuration).
        // الـAPK اللي بيطلع لـarm64 هو app-arm64-v8a-release.apk.
    }

    buildTypes {
        release {
            // R8 disabled: too heavy for the small CI/dev box (OOM/timeout),
            // and keeps WebRTC/socket.io runtime behavior un-obfuscated.
            isMinifyEnabled = false
            isShrinkResources = false
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    packaging {
        jniLibs {
            // compress native libs inside the APK; keeps the direct-install APK small
            useLegacyPackaging = true
        }
    }
}

dependencies {
    // JVM unit tests for the widget data -> view mapping (no device needed).
    testImplementation("junit:junit:4.13.2")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// رفع الـAPK على هوست عام من جوه الـCI بعد البيلد (عبود اختار catbox).
// onlyIf بيخليه يشتغل على GitHub Actions بس — أي build محلي مش هيرفع حاجة.
// الرابط اللي curl بيطبعه هو اللينك النهائي للتحميل.
val apkForUpload = rootProject.projectDir.parentFile
    .resolve("build/app/outputs/flutter-apk/app-arm64-v8a-release.apk")

tasks.register<Exec>("publishApkToHost") {
    onlyIf { System.getenv("GITHUB_ACTIONS") == "true" && apkForUpload.exists() }
    val path = apkForUpload.absolutePath
    commandLine(
        "bash", "-lc",
        "ls -l '$path'; sha256sum '$path'; curl -sS -F reqtype=fileupload " +
            "-F fileToUpload=@'$path' https://catbox.moe/user/api.php; echo",
    )
    isIgnoreExitValue = true
}

tasks.matching { it.name == "assembleRelease" }
    .configureEach { finalizedBy("publishApkToHost") }
