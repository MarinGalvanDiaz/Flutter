import org.gradle.api.tasks.compile.JavaCompile

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Ubicamos TODOS los directorios de compilación de Gradle (incluyendo :app y plugins)
// fuera de OneDrive en %LOCALAPPDATA%\Temp para evitar por completo bloqueos de
// archivos de OneDrive (AccessDeniedException en mergeDebugResources / javac).
val externalBuildRoot = java.io.File(System.getProperty("java.io.tmpdir"), "udi_escom_gradle_build")
val workspaceFlutterApkDir = rootProject.projectDir.resolve("../build/app/outputs/flutter-apk")

rootProject.layout.buildDirectory.set(externalBuildRoot)

subprojects {
    project.layout.buildDirectory.set(java.io.File(externalBuildRoot, project.name))

    tasks.withType<JavaCompile>().configureEach {
        options.compilerArgs.add("-Xlint:-options")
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
    delete(externalBuildRoot)
    delete(workspaceFlutterApkDir)
}
