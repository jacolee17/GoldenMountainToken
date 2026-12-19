pluginManagement {
    repositories {
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        mavenCentral()
        gradlePluginPortal()
        maven {
            url = uri("https://artifact.bytedance.com/repository/Volcengine")
            name = "VolcengineMaven"
        }
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
        maven {
            url = uri("https://artifact.bytedance.com/repository/Volcengine")
            name = "VolcengineMaven"
        }
    }
}

rootProject.name = "GoldenMountainSpatial"
include(":app")

// Environments without PICO Spatial Editor (e.g. Linux CI) can build with
// `-PskipEditorAsset=true` (default in gradle.properties until Mac setup).
val skipEditorAsset = providers.gradleProperty("skipEditorAsset")
    .map { it.equals("true", ignoreCase = true) }
    .getOrElse(true)

if (!skipEditorAsset) {
    include(":editor-asset")
}
