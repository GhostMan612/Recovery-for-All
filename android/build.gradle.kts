// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

allprojects {
    repositories {
        google()
        mavenCentral()
        // The Atlas SDK is published by Metro-IntelliTrip to an append-only
        // branch, not to Maven Central. Override -PatlasMavenUrl with a file
        // URI when testing a staged publication; the default is the same
        // immutable repository CI resolves. The content filter keeps Gradle
        // from asking this repository for unrelated dependencies.
        val atlasMavenUrl = providers.gradleProperty("atlasMavenUrl").orNull
            ?: "https://raw.githubusercontent.com/GhostMan612/Metro-IntelliTrip/atlas-maven"
        maven {
            name = "atlas"
            url = uri(atlasMavenUrl)
            content { includeGroup("com.intellitrip.atlas") }
        }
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
    
    project.afterEvaluate {
        // PB-m5: the compileSdk force below is load-bearing, not redundant.
        // The audit's "redundant" claim holds only for the app module (whose
        // `compileSdk = flutter.compileSdkVersion` already resolves to
        // Flutter 3.47.7's default of 36). It does NOT hold for the plugin
        // subprojects this block also covers: flutter_secure_storage 11.0.0
        // declares `compileSdk = 37`, and AGP's checkAarMetadata fails a
        // module whose dependency AAR declares a minCompileSdk above the
        // module's own compileSdk — so an unforced flutter_secure_storage
        // would fail :app:checkDebugAarMetadata / checkReleaseAarMetadata
        // against the app's 36. The low-side plugins (mobile_scanner 3.5.7
        // at 33, llama_cpp_dart 0.2.2 at 34, sqlcipher_flutter_libs 0.6.8 at
        // 34) are normalized up to 36 by the same force. Dropping the force
        // was considered and rejected on this evidence; what changes here is
        // the failure mode. The bare `catch (e: Throwable) { }` that used to
        // swallow every failure is now a loud GradleException: if a future
        // AGP renames setCompileSdk / setCompileSdkVersion or
        // getCompileOptions, the build goes red with the cause attached
        // instead of silently drifting unforced.
        val androidExt = project.extensions.findByName("android")
        if (androidExt != null) {
            try {
                // Force compileSdk 36 across the board
                try {
                    androidExt.javaClass.getMethod("setCompileSdk", Int::class.java).invoke(androidExt, 36)
                } catch (e: Throwable) {
                    androidExt.javaClass.getMethod("setCompileSdkVersion", Int::class.java).invoke(androidExt, 36)
                }

                val compileOptions = androidExt.javaClass.getMethod("getCompileOptions").invoke(androidExt)
                compileOptions.javaClass.getMethod("setSourceCompatibility", JavaVersion::class.java).invoke(compileOptions, JavaVersion.VERSION_17)
                compileOptions.javaClass.getMethod("setTargetCompatibility", JavaVersion::class.java).invoke(compileOptions, JavaVersion.VERSION_17)
            } catch (e: Throwable) {
                throw GradleException(
                    "PB-m5: could not apply the compileSdk 36 / Java 17 force to subproject '${project.name}'. " +
                    "AGP may have renamed setCompileSdk / setCompileSdkVersion or getCompileOptions. " +
                    "Refusing to continue unforced: an unforced flutter_secure_storage (compileSdk 37) " +
                    "trips :app:checkAarMetadata against the app's 36. " +
                    "Cause: ${e::class.java.name}: ${e.message}"
                )
            }
        }

        project.tasks.withType<JavaCompile>().configureEach {
            sourceCompatibility = "17"
            targetCompatibility = "17"
        }
        
        project.tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
            compilerOptions {
                jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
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