import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

/**
 * EMAS 推送与厂商通道参数只由部署环境注入，绝不写入版本库。
 *
 * 取值顺序：`local.properties`（已被 .gitignore 忽略）→ Gradle 属性（`-P<name>=`）→
 * 同名环境变量。全部缺省时为空串：构建仍可通过，但运行期 `PushServiceFactory.init`
 * 与厂商注册会失败并按 best-effort 记录，不影响应用内通知读取。
 */
val emasLocalProperties = Properties().apply {
    val file = rootProject.file("local.properties")
    if (file.isFile) {
        file.inputStream().use { load(it) }
    }
}

fun emasValue(name: String): String =
    sequenceOf(
        emasLocalProperties.getProperty(name),
        providers.gradleProperty(name).orNull,
        providers.environmentVariable(name).orNull,
    ).firstOrNull { !it.isNullOrBlank() }?.trim() ?: ""

/** 生成本地 Kotlin 字符串字面量；空值保持空串，不做默认值伪造。 */
fun emasLiteral(name: String): String = "\"" + emasValue(name).replace("\\", "\\\\").replace("\"", "\\\"") + "\""

android {
    namespace = "com.pandora.actions"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // EMAS 控制台登记的 Android 包名必须与此 Application ID 完全一致。
        applicationId = "com.pandora.actions"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        multiDexEnabled = true
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        // Version values are sourced from pubspec.yaml.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // 华为、荣耀、vivo 的 AppID 由各厂商 SDK 从 Manifest 读取；值来自部署注入。
        manifestPlaceholders["HUAWEI_APP_ID"] = emasValue("HUAWEI_APP_ID")
        manifestPlaceholders["HONOR_APP_ID"] = emasValue("HONOR_APP_ID")
        manifestPlaceholders["VIVO_API_KEY"] = emasValue("VIVO_API_KEY")
        manifestPlaceholders["VIVO_APP_ID"] = emasValue("VIVO_APP_ID")

        // 小米、OPPO、魅族在注册方法中传参，不写 Manifest 元数据。
        // 华为、荣耀仅在配置非空时注册；vivo/iQOO 由 VivoRegister 自行判断。
        // EMAS AppKey/AppSecret 只经 PushInitConfig 传入，不使用 Manifest 元数据。
        buildConfigField("String", "EMAS_APP_KEY", emasLiteral("EMAS_APP_KEY"))
        buildConfigField("String", "EMAS_APP_SECRET", emasLiteral("EMAS_APP_SECRET"))
        buildConfigField("String", "HUAWEI_APP_ID", emasLiteral("HUAWEI_APP_ID"))
        buildConfigField("String", "HONOR_APP_ID", emasLiteral("HONOR_APP_ID"))
        buildConfigField("String", "XIAOMI_APP_ID", emasLiteral("XIAOMI_APP_ID"))
        buildConfigField("String", "XIAOMI_APP_KEY", emasLiteral("XIAOMI_APP_KEY"))
        buildConfigField("String", "OPPO_APP_KEY", emasLiteral("OPPO_APP_KEY"))
        buildConfigField("String", "OPPO_APP_SECRET", emasLiteral("OPPO_APP_SECRET"))
        buildConfigField("String", "MEIZU_APP_ID", emasLiteral("MEIZU_APP_ID"))
        buildConfigField("String", "MEIZU_APP_KEY", emasLiteral("MEIZU_APP_KEY"))
    }

    buildFeatures {
        // EMAS/厂商参数经 BuildConfig 注入，避免明文落在合并后的 Manifest。
        buildConfig = true
    }

    buildTypes {
        release {
            // Current dev/release APKs use the debug key. Production distribution
            // needs a signing key supplied by the app owner; never commit that key.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // EMAS 移动推送 4.0.1：只通过 Maven 固定版本引入，保留传递依赖。
    // ZIP 的 AAR 仅作版本基线，不进 libs、不用 files(...)/@aar/transitive=false。
    implementation("com.aliyun.ams:alicloud-android-push:4.0.1")
    implementation("com.aliyun.ams:alicloud-android-third-push:4.0.1")
    implementation("com.aliyun.ams:alicloud-android-third-push-xiaomi:4.0.1")
    implementation("com.aliyun.ams:alicloud-android-third-push-huawei:4.0.1")
    implementation("com.aliyun.ams:alicloud-android-third-push-honor:4.0.1")
    implementation("com.aliyun.ams:alicloud-android-third-push-oppo:4.0.1")
    implementation("com.aliyun.ams:alicloud-android-third-push-vivo:4.0.1")
    implementation("com.aliyun.ams:alicloud-android-third-push-meizu:4.0.1")
    // JVM 单元测试只覆盖 PushBindingGuard 的纯状态机，不触碰 Android/EMAS。
    testImplementation("junit:junit:4.13.2")
    androidTestImplementation("junit:junit:4.13.2")
    androidTestImplementation("androidx.test:core:1.6.1")
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
}

flutter {
    source = "../.."
}
