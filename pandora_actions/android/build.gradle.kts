allprojects {
    repositories {
        google()
        mavenCentral()
        // EMAS 移动推送 4.0.1 主 SDK 与厂商扩展包（官方 4.x 接入指南指定的阿里云仓库）。
        maven { url = uri("https://maven.aliyun.com/nexus/content/repositories/releases/") }
        // 荣耀推送 SDK 仓库。
        maven { url = uri("https://developer.hihonor.com/repo") }
        // 华为 HMS 仓库。
        maven { url = uri("https://developer.huawei.com/repo/") }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
