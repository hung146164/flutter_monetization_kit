// Flow: Idempotent CLI patcher configuring AndroidManifest, Gradle minSdk, and iOS Info.plist.
// Public: NativePatcher, NativePatchOptions, NativePatchReport, PatchFileResult
// Depends: dart:convert, dart:io
// CalledBy: bin/setup_monetization.dart, test/setup_monetization_test.dart

import 'dart:convert';
import 'dart:io';

/// Configuration options for patching native Android and iOS monetization files.
class NativePatchOptions {
  const NativePatchOptions({
    this.appDir = '.',
    this.androidAppId = defaultAndroidTestAppId,
    this.iosAppId = defaultIosTestAppId,
    this.minSdk = 21,
    this.attMessage = defaultAttMessage,
    this.overrideAttMessage = false,
    this.skAdNetworkIds = const ['cstr6suwn9.skadnetwork'],
    this.dryRun = false,
  });

  static const String defaultAndroidTestAppId =
      'ca-app-pub-3940256099942544~3347511713';
  static const String defaultIosTestAppId =
      'ca-app-pub-3940256099942544~1458002511';
  static const String defaultAttMessage =
      'This identifier will be used to deliver personalized ads to you.';

  final String appDir;
  final String androidAppId;
  final String iosAppId;
  final int minSdk;
  final String attMessage;
  final bool overrideAttMessage;
  final List<String> skAdNetworkIds;
  final bool dryRun;

  factory NativePatchOptions.fromConfigFile(
    String configPath, {
    String appDir = '.',
    bool dryRun = false,
  }) {
    final raw = File(configPath).readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final android = json['android'] as Map<String, dynamic>?;
    final ios = json['ios'] as Map<String, dynamic>?;
    final skIds = (ios?['skAdNetworkIds'] as List?)?.cast<String>();
    final att = ios?['attMessage'] as String?;
    return NativePatchOptions(
      appDir: appDir,
      androidAppId:
          (android?['appId'] as String?) ?? defaultAndroidTestAppId,
      iosAppId: (ios?['appId'] as String?) ?? defaultIosTestAppId,
      minSdk: (android?['minSdk'] as int?) ?? 21,
      attMessage: att ?? defaultAttMessage,
      overrideAttMessage: att != null && att.trim().isNotEmpty,
      skAdNetworkIds: (skIds != null && skIds.isNotEmpty)
          ? skIds
          : const ['cstr6suwn9.skadnetwork'],
      dryRun: dryRun,
    );
  }
}

class PatchFileResult {
  const PatchFileResult({
    required this.path,
    required this.changed,
    required this.summary,
  });

  final String path;
  final bool changed;
  final String summary;
}

class NativePatchReport {
  const NativePatchReport(this.results);
  final List<PatchFileResult> results;
  bool get hasChanges => results.any((r) => r.changed);
}

/// Idempotently patches Flutter host app native manifests for AdMob + Billing.
class NativePatcher {
  const NativePatcher();

  Future<NativePatchReport> run(NativePatchOptions options) async {
    final sep = Platform.pathSeparator;
    final root = options.appDir.endsWith(sep)
        ? options.appDir.substring(0, options.appDir.length - 1)
        : options.appDir;

    final results = <PatchFileResult>[
      await _patchFile(
        '$root${sep}android${sep}app${sep}src${sep}main${sep}AndroidManifest.xml',
        (content) => patchAndroidManifest(content, options.androidAppId),
        options.dryRun,
        'AdMob APPLICATION_ID & BILLING permission',
      ),
      await _patchGradle(root, sep, options),
      await _patchFile(
        '$root${sep}ios${sep}Runner${sep}Info.plist',
        (content) => patchIosInfoPlist(content, options),
        options.dryRun,
        'GADApplicationIdentifier, ATT & SKAdNetworkItems',
      ),
    ];
    return NativePatchReport(results);
  }

  Future<PatchFileResult> _patchGradle(
    String root,
    String sep,
    NativePatchOptions options,
  ) async {
    final ktsPath = '$root${sep}android${sep}app${sep}build.gradle.kts';
    final groovyPath = '$root${sep}android${sep}app${sep}build.gradle';
    final targetPath = File(ktsPath).existsSync() ? ktsPath : groovyPath;
    return _patchFile(
      targetPath,
      (content) => patchAndroidGradle(content, minSdk: options.minSdk),
      options.dryRun,
      'minSdk >= ${options.minSdk}',
    );
  }

  Future<PatchFileResult> _patchFile(
    String path,
    String Function(String current) transform,
    bool dryRun,
    String label,
  ) async {
    final file = File(path);
    if (!await file.exists()) {
      return PatchFileResult(path: path, changed: false, summary: 'Skipped (missing)');
    }
    final current = await file.readAsString();
    final updated = transform(current);
    final changed = updated != current;
    if (changed && !dryRun) {
      await file.writeAsString(updated);
    }
    final status = !changed
        ? 'Already up to date'
        : (dryRun ? 'Would update ($label)' : 'Updated ($label)');
    return PatchFileResult(path: path, changed: changed, summary: status);
  }

  /// Idempotently injects BILLING permission and AdMob APPLICATION_ID meta-data.
  String patchAndroidManifest(String xml, String androidAppId) {
    var out = xml;
    const billingName = 'com.android.vending.BILLING';
    if (!RegExp('android:name\\s*=\\s*["\']$billingName["\']').hasMatch(out)) {
      const tag = '    <uses-permission android:name="$billingName" />\n';
      final appMatch = RegExp(r'<application\b').firstMatch(out);
      if (appMatch != null) {
        out = out.replaceRange(appMatch.start, appMatch.start, tag);
      }
    }

    const metaKey = 'com.google.android.gms.ads.APPLICATION_ID';
    final metaRegex = RegExp(
      r'''<meta-data\b[^>]*android:name\s*=\s*["']'''
      '${RegExp.escape(metaKey)}'
      r'''["'][^>]*(?:/>|>[\s\S]*?</meta-data>)''',
    );
    final existingMeta = metaRegex.firstMatch(out);
    if (existingMeta != null) {
      final block = existingMeta.group(0)!;
      final valueRegex = RegExp(r'''android:value\s*=\s*["']([^"']*)["']''');
      final replacedBlock = valueRegex.hasMatch(block)
          ? block.replaceFirst(valueRegex, 'android:value="$androidAppId"')
          : block.replaceFirst('<meta-data', '<meta-data android:value="$androidAppId"');
      out = out.replaceRange(existingMeta.start, existingMeta.end, replacedBlock);
    } else {
      final metaTag =
          '        <meta-data\n'
          '            android:name="$metaKey"\n'
          '            android:value="$androidAppId" />\n';
      final closeApp = RegExp(r'[ \t]*</application>');
      final match = closeApp.firstMatch(out);
      if (match != null) {
        out = out.replaceRange(match.start, match.start, metaTag);
      }
    }
    return out;
  }

  /// Idempotently enforces `minSdk >= [minSdk]` in build.gradle(.kts).
  String patchAndroidGradle(String gradle, {int minSdk = 21}) {
    var out = gradle;
    // Handle `minSdk = flutter.minSdkVersion` (Kotlin DSL)
    out = out.replaceAllMapped(
      RegExp(r'\b(minSdk\s*=\s*)flutter\.minSdkVersion\b'),
      (m) => '${m[1]}maxOf($minSdk, flutter.minSdkVersion)',
    );
    // Handle `minSdkVersion flutter.minSdkVersion` (Groovy)
    out = out.replaceAllMapped(
      RegExp(r'\b(minSdkVersion\s+)flutter\.minSdkVersion\b'),
      (m) => '${m[1]}Math.max($minSdk, flutter.minSdkVersion)',
    );
    // Upgrade numeric `minSdk = 16` or `minSdkVersion 19` when < minSdk
    out = out.replaceAllMapped(
      RegExp(r'\b(minSdk(?:Version)?\s*(?:=\s*)?)(\d+)\b'),
      (m) {
        final current = int.parse(m[2]!);
        return current < minSdk ? '${m[1]}$minSdk' : m[0]!;
      },
    );
    return out;
  }

  /// Idempotently updates Info.plist keys for AdMob, ATT, and SKAdNetwork.
  String patchIosInfoPlist(String plist, NativePatchOptions options) {
    var out = _upsertPlistString(
      plist,
      key: 'GADApplicationIdentifier',
      value: options.iosAppId,
      overwriteExisting: true,
    );
    out = _upsertPlistString(
      out,
      key: 'NSUserTrackingUsageDescription',
      value: options.attMessage,
      overwriteExisting: options.overrideAttMessage,
    );
    out = _upsertSkAdNetworkItems(out, options.skAdNetworkIds);
    return out;
  }

  String _upsertPlistString(
    String plist, {
    required String key,
    required String value,
    required bool overwriteExisting,
  }) {
    final keyPattern = RegExp(
      '(<key>${RegExp.escape(key)}</key>\\s*<string>)([^<]*)(</string>)',
    );
    final match = keyPattern.firstMatch(plist);
    if (match != null) {
      if (!overwriteExisting) return plist;
      return plist.replaceRange(match.start, match.end, '${match[1]}$value${match[3]}');
    }
    final entry = '\t<key>$key</key>\n\t<string>$value</string>\n';
    return _insertBeforeRootDictClose(plist, entry);
  }

  String _upsertSkAdNetworkItems(String plist, List<String> ids) {
    if (ids.isEmpty) return plist;
    final arrayPattern = RegExp(
      r'(<key>SKAdNetworkItems</key>\s*<array>)([\s\S]*?)(</array>)',
    );
    final match = arrayPattern.firstMatch(plist);
    if (match != null) {
      var body = match[2]!;
      final toAppend = StringBuffer();
      for (final id in ids) {
        if (!body.contains('<string>$id</string>')) {
          toAppend.write(
            '\t\t<dict>\n'
            '\t\t\t<key>SKAdNetworkIdentifier</key>\n'
            '\t\t\t<string>$id</string>\n'
            '\t\t</dict>\n',
          );
        }
      }
      if (toAppend.isEmpty) return plist;
      final prefix = body.endsWith('\n') || body.isEmpty ? '' : '\n';
      final suffix = body.trim().isEmpty ? '\t' : '';
      return plist.replaceRange(
        match.start,
        match.end,
        '${match[1]}$body$prefix$toAppend$suffix${match[3]}',
      );
    }

    final buffer = StringBuffer('\t<key>SKAdNetworkItems</key>\n\t<array>\n');
    for (final id in ids) {
      buffer.write(
        '\t\t<dict>\n'
        '\t\t\t<key>SKAdNetworkIdentifier</key>\n'
        '\t\t\t<string>$id</string>\n'
        '\t\t</dict>\n',
      );
    }
    buffer.write('\t</array>\n');
    return _insertBeforeRootDictClose(plist, buffer.toString());
  }

  String _insertBeforeRootDictClose(String plist, String block) {
    final rootClose = RegExp(r'</dict>\s*</plist>');
    final match = rootClose.firstMatch(plist);
    if (match == null) return plist;
    return plist.replaceRange(match.start, match.start, block);
  }
}
