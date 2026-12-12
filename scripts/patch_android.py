"""Menyiapkan folder android/ hasil 'flutter create' untuk notifikasi (manifest + desugaring) & JVM 17."""
import glob, re

p = 'android/app/src/main/AndroidManifest.xml'
s = open(p).read()
if 'POST_NOTIFICATIONS' not in s:
    perm = ('    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
            '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n')
    s = s.replace('<application', perm + '<application', 1)
if 'ScheduledNotificationReceiver' not in s:
    rec = ('        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>\n'
           '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
           '            <intent-filter>\n'
           '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
           '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n'
           '            </intent-filter>\n'
           '        </receiver>\n')
    s = s.replace('</application>', rec + '    </application>', 1)
open(p, 'w').write(s)

g = glob.glob('android/app/build.gradle*')[0]
t = open(g).read()
kts = g.endswith('.kts')
flag = 'isCoreLibraryDesugaringEnabled = true' if kts else 'coreLibraryDesugaringEnabled true'
dep = ('coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' if kts
       else 'coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.4"')
if 'desugaring' not in t:
    t, n = re.subn(r'compileOptions\s*\{', lambda m: m.group(0) + '\n        ' + flag, t, count=1)
    if n == 0:
        raise SystemExit('compileOptions tidak ditemukan di ' + g)
    t += '\ndependencies {\n    ' + dep + '\n}\n'
open(g, 'w').write(t)

# Samakan JavaCompile dan KotlinCompile ke JVM 17 di semua subproyek
rb = glob.glob('android/build.gradle*')[0]
rt = open(rb).read()
if rb.endswith('.kts'):
    rt += '''
subprojects {
    tasks.withType<JavaCompile>().configureEach {
        sourceCompatibility = JavaVersion.VERSION_17.toString()
        targetCompatibility = JavaVersion.VERSION_17.toString()
    }
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }
}
'''
else:
    rt += '''
subprojects {
    tasks.withType(JavaCompile).configureEach {
        sourceCompatibility = JavaVersion.VERSION_17.toString()
        targetCompatibility = JavaVersion.VERSION_17.toString()
    }
    tasks.withType(org.jetbrains.kotlin.gradle.tasks.KotlinCompile).configureEach {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }
}
'''
open(rb, 'w').write(rt)
print('Android patched:', g, 'dan', rb)
