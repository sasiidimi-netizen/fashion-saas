# Toolchain (build machine: 1 CPU, 2 GB RAM, no swap)
Flutter 3.50.1 stable, JDK 17 (Temurin), Android SDK platform 36 / build-tools 36.0.0, Gradle via wrapper. Env: docs/build-env.sh.
Debug APK builds with: flutter build apk --debug --target-platform android-arm64 (about 80 s once deps are cached).
Gotcha: kill leftover Kotlin/Gradle java daemons before building, they eat RAM and the Gradle daemon dies. ~/.gradle/gradle.properties: -Xmx512m, no daemon, workers.max=1, kotlin in-process.
