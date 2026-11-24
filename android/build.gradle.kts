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

val tempPluginBuildRoot = java.io.File(System.getProperty("java.io.tmpdir"), "udi_escom_gradle_plugins")

subprojects {
    if (project.name == "app") {
        val appBuildDir: Directory = newBuildDir.dir(project.name)
        project.layout.buildDirectory.value(appBuildDir)
    } else {
        // Ubica los directorios intermedios de los plugins fuera de OneDrive
        // para evitar bloqueos de archivos (IOException: Unable to delete directory) en Windows.
        project.layout.buildDirectory.set(java.io.File(tempPluginBuildRoot, project.name))
    }

    afterEvaluate {
        extensions.findByType<com.android.build.api.dsl.LibraryExtension>()?.apply {
            if ((compileSdk ?: 0) < 36) {
                compileSdk = 36
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
