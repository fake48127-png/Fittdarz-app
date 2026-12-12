# FITTRACK
1. `flutter create --platforms=android fittrack` lalu salin `lib/` dan `pubspec.yaml` ke dalamnya
2. `flutter pub get && flutter run`

## Setup notifikasi (Android) — sekali saja
1. `android/app/src/main/AndroidManifest.xml`, di dalam `<manifest>` sebelum `<application>`:
   `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>`
   `<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>`
   Di dalam `<application>`:
   `<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>`
   `<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver"><intent-filter><action android:name="android.intent.action.BOOT_COMPLETED"/><action android:name="android.intent.action.MY_PACKAGE_REPLACED"/></intent-filter></receiver>`
2. `android/app/build.gradle(.kts)`: di `compileOptions` tambahkan `isCoreLibraryDesugaringEnabled = true`
   (Groovy: `coreLibraryDesugaringEnabled true`), dan di `dependencies`:
   `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")`

## Build APK lewat GitHub
Unggah isi folder ini ke repo GitHub (termasuk `.github/` dan `scripts/`), lalu buka tab Actions -> "Build APK" -> Run workflow. APK ada di bagian Artifacts. Langkah setup notifikasi di atas dikerjakan otomatis oleh `scripts/patch_android.py`.
