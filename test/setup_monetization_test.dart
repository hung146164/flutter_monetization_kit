// Flow: Tests verifying NativePatcher dry-run, Groovy/KTS Gradle, and strict idempotency.
// Public: main
// Depends: dart:io, package:flutter_test/flutter_test.dart, package:flutter_monetization_kit/cli/native_patcher.dart
// CalledBy: flutter test

import 'dart:io';

import 'package:flutter_monetization_kit/cli/native_patcher.dart';
import 'package:flutter_test/flutter_test.dart';

const String _sampleManifest = '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application
        android:label="demo"
        android:name="\${applicationName}">
        <activity android:name=".MainActivity" />
    </application>
</manifest>
''';

const String _sampleGradleKts = '''
android {
    defaultConfig {
        applicationId = "com.example.demo"
        minSdk = flutter.minSdkVersion
        targetSdk = 35
    }
}
''';

const String _sampleGradleGroovy = '''
android {
    defaultConfig {
        applicationId "com.example.demo"
        minSdkVersion 16
        targetSdkVersion 35
    }
}
''';

const String _samplePlist = '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>CFBundleName</key>
\t<string>demo</string>
</dict>
</plist>
''';

Future<Directory> _createTempFlutterApp({bool groovy = false}) async {
  final root = await Directory.systemTemp.createTemp('fmk_patcher_test_');
  final sep = Platform.pathSeparator;
  File('${root.path}${sep}android${sep}app${sep}src${sep}main${sep}AndroidManifest.xml')
    ..createSync(recursive: true)
    ..writeAsStringSync(_sampleManifest);
  File(
    '${root.path}${sep}android${sep}app$sep${groovy ? 'build.gradle' : 'build.gradle.kts'}',
  )
    ..createSync(recursive: true)
    ..writeAsStringSync(groovy ? _sampleGradleGroovy : _sampleGradleKts);
  File('${root.path}${sep}ios${sep}Runner${sep}Info.plist')
    ..createSync(recursive: true)
    ..writeAsStringSync(_samplePlist);
  return root;
}

int _countOccurrences(String source, String needle) =>
    RegExp(RegExp.escape(needle)).allMatches(source).length;

void main() {
  const patcher = NativePatcher();

  test('dry-run leaves files untouched while reporting changes', () async {
    final appDir = await _createTempFlutterApp();
    addTearDown(() => appDir.deleteSync(recursive: true));

    final report = await patcher.run(
      NativePatchOptions(appDir: appDir.path, dryRun: true),
    );
    expect(report.hasChanges, isTrue);

    final sep = Platform.pathSeparator;
    final manifest = File(
      '${appDir.path}${sep}android${sep}app${sep}src${sep}main${sep}AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, _sampleManifest);
  });

  test('running patcher twice is strictly idempotent with zero duplicates', () async {
    final appDir = await _createTempFlutterApp();
    addTearDown(() => appDir.deleteSync(recursive: true));
    final sep = Platform.pathSeparator;

    final first = await patcher.run(NativePatchOptions(appDir: appDir.path));
    expect(first.hasChanges, isTrue);

    final manifestFile = File(
      '${appDir.path}${sep}android${sep}app${sep}src${sep}main${sep}AndroidManifest.xml',
    );
    final gradleFile = File('${appDir.path}${sep}android${sep}app${sep}build.gradle.kts');
    final plistFile = File('${appDir.path}${sep}ios${sep}Runner${sep}Info.plist');

    final manifestAfter1 = manifestFile.readAsStringSync();
    final gradleAfter1 = gradleFile.readAsStringSync();
    final plistAfter1 = plistFile.readAsStringSync();

    expect(manifestAfter1, contains('com.android.vending.BILLING'));
    expect(manifestAfter1, contains(NativePatchOptions.defaultAndroidTestAppId));
    expect(gradleAfter1, contains('maxOf(21, flutter.minSdkVersion)'));
    expect(plistAfter1, contains('GADApplicationIdentifier'));
    expect(plistAfter1, contains(NativePatchOptions.defaultIosTestAppId));
    expect(plistAfter1, contains('NSUserTrackingUsageDescription'));
    expect(plistAfter1, contains('cstr6suwn9.skadnetwork'));

    // Second run must report 0 changes and produce identical files.
    final second = await patcher.run(NativePatchOptions(appDir: appDir.path));
    expect(second.hasChanges, isFalse);
    expect(manifestFile.readAsStringSync(), manifestAfter1);
    expect(gradleFile.readAsStringSync(), gradleAfter1);
    expect(plistFile.readAsStringSync(), plistAfter1);

    expect(_countOccurrences(manifestAfter1, 'com.android.vending.BILLING'), 1);
    expect(
      _countOccurrences(manifestAfter1, 'com.google.android.gms.ads.APPLICATION_ID'),
      1,
    );
    expect(_countOccurrences(plistAfter1, '<key>GADApplicationIdentifier</key>'), 1);
    expect(_countOccurrences(plistAfter1, '<key>SKAdNetworkItems</key>'), 1);
    expect(_countOccurrences(plistAfter1, 'cstr6suwn9.skadnetwork'), 1);

    // Updating to a new App ID replaces value in-place with zero duplication.
    final third = await patcher.run(
      NativePatchOptions(
        appDir: appDir.path,
        androidAppId: 'ca-app-pub-9999999999999999~1111111111',
        iosAppId: 'ca-app-pub-9999999999999999~2222222222',
      ),
    );
    expect(third.hasChanges, isTrue);
    final manifestAfter3 = manifestFile.readAsStringSync();
    final plistAfter3 = plistFile.readAsStringSync();
    expect(manifestAfter3, contains('ca-app-pub-9999999999999999~1111111111'));
    expect(plistAfter3, contains('ca-app-pub-9999999999999999~2222222222'));
    expect(
      _countOccurrences(manifestAfter3, 'com.google.android.gms.ads.APPLICATION_ID'),
      1,
    );
    expect(_countOccurrences(plistAfter3, '<key>GADApplicationIdentifier</key>'), 1);
  });

  test('upgrades Groovy build.gradle minSdkVersion < 21 idempotently', () async {
    final appDir = await _createTempFlutterApp(groovy: true);
    addTearDown(() => appDir.deleteSync(recursive: true));
    final sep = Platform.pathSeparator;

    await patcher.run(NativePatchOptions(appDir: appDir.path));
    final gradle = File('${appDir.path}${sep}android${sep}app${sep}build.gradle')
        .readAsStringSync();
    expect(gradle, contains('minSdkVersion 21'));

    final second = await patcher.run(NativePatchOptions(appDir: appDir.path));
    expect(second.hasChanges, isFalse);
  });
}
