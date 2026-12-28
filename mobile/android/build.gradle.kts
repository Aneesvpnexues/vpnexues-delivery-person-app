plugins {
    // Add the dependency for the Google services Gradle plugin
    id("com.google.gms.google-services") version "4.6.0" apply false
}

allprojects {
    repositories {
        google()
        mavenCentral()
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

// Some third-party Flutter plugins (e.g. vibration 2.x) still compile against
// older Android SDKs. Force a modern compileSdk for library modules so their
// AndroidX dependencies resolve.
subprojects {
    plugins.withId("com.android.library") {
        val androidExt = extensions.findByName("android") ?: return@withId
        fun forceCompileSdk() {
            val clazz = androidExt.javaClass
            listOf("compileSdkVersion", "setCompileSdkVersion", "setCompileSdk").forEach { name ->
                runCatching { clazz.getMethod(name, Int::class.javaPrimitiveType).invoke(androidExt, 36) }
                runCatching { clazz.getMethod(name, Int::class.java).invoke(androidExt, 36) }
            }
        }
        forceCompileSdk()
        afterEvaluate { forceCompileSdk() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}