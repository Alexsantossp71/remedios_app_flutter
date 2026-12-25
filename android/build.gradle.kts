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

// Piso de compileSdk dos subprojetos de plugins: alguns (ex. file_picker)
// compilam contra android-34 enquanto suas dependências (ex.
// flutter_plugin_android_lifecycle) exigem 36 — o AGP 9 transforma isso em
// erro de checkAarMetadata. Sobe o piso por reflexão: o root não aplica o
// plugin Android e não tem os tipos AGP no classpath do Kotlin DSL.
// (Descoberto ao ligar o build de APK no CI — native-builds.yml, 25/12/2026.)
subprojects {
    // :app já foi avaliado via evaluationDependsOn acima — registrar
    // afterEvaluate nele lança "project is already evaluated"; e o app
    // já compila contra o compileSdk do Flutter (36).
    if (name != "app") {
        afterEvaluate {
        val android = extensions.findByName("android") ?: return@afterEvaluate
        try {
            val current = android.javaClass
                .getMethod("getCompileSdkVersion")
                .invoke(android) as? String
            val currentSdk = current?.filter { it.isDigit() }?.toIntOrNull() ?: 0
            if (currentSdk < 36) {
                android.javaClass
                    .getMethod("compileSdkVersion", Integer.TYPE)
                    .invoke(android, 36)
            }
        } catch (_: Exception) {
            // módulo sem compileSdk sobrescritível — deixa como está.
        }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
