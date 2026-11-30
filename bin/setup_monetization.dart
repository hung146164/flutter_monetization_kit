// Flow: Executable CLI entrypoint invoking NativePatcher with parsed flags.
// Public: main
// Depends: dart:io, package:flutter_monetization_kit/cli/native_patcher.dart
// CalledBy: `dart run flutter_monetization_kit:setup_monetization`

import 'dart:io';

import 'package:flutter_monetization_kit/cli/native_patcher.dart';

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    _printUsage();
    return;
  }

  final parsed = _parseArgs(args);
  if (parsed == null) {
    exitCode = 64;
    return;
  }

  final report = await const NativePatcher().run(parsed);
  for (final item in report.results) {
    stdout.writeln('[${item.changed ? 'CHANGED' : 'OK'}] ${item.path}: ${item.summary}');
  }
  if (parsed.dryRun) {
    stdout.writeln(
      report.hasChanges
          ? 'Dry-run complete: pending changes shown above (no files modified).'
          : 'Dry-run complete: native files are already up to date.',
    );
  }
}

NativePatchOptions? _parseArgs(List<String> args) {
  String appDir = '.';
  String? configPath;
  String? androidAppId;
  String? iosAppId;
  String? attMessage;
  int? minSdk;
  var dryRun = false;

  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--dry-run') {
      dryRun = true;
      continue;
    }
    String? nextValue() {
      if (i + 1 >= args.length) {
        stderr.writeln('Missing value for $arg');
        return null;
      }
      return args[++i];
    }

    switch (arg) {
      case '--app-dir':
        appDir = nextValue() ?? '';
        if (appDir.isEmpty) return null;
      case '--config':
        configPath = nextValue();
        if (configPath == null) return null;
      case '--android-app-id':
        androidAppId = nextValue();
        if (androidAppId == null) return null;
      case '--ios-app-id':
        iosAppId = nextValue();
        if (iosAppId == null) return null;
      case '--att-message':
        attMessage = nextValue();
        if (attMessage == null) return null;
      case '--min-sdk':
        final raw = nextValue();
        minSdk = raw == null ? null : int.tryParse(raw);
        if (minSdk == null) {
          stderr.writeln('Invalid --min-sdk value.');
          return null;
        }
      default:
        stderr.writeln('Unknown option: $arg');
        _printUsage();
        return null;
    }
  }

  final base = configPath != null
      ? NativePatchOptions.fromConfigFile(configPath, appDir: appDir, dryRun: dryRun)
      : NativePatchOptions(appDir: appDir, dryRun: dryRun);

  return NativePatchOptions(
    appDir: base.appDir,
    androidAppId: androidAppId ?? base.androidAppId,
    iosAppId: iosAppId ?? base.iosAppId,
    minSdk: minSdk ?? base.minSdk,
    attMessage: attMessage ?? base.attMessage,
    overrideAttMessage: attMessage != null || base.overrideAttMessage,
    skAdNetworkIds: base.skAdNetworkIds,
    dryRun: dryRun,
  );
}

void _printUsage() {
  stdout.writeln('''
setup_monetization - Idempotent native AdMob & IAP config patcher

Usage:
  dart run flutter_monetization_kit:setup_monetization [options]

Options:
  --app-dir <path>          Flutter app root directory (default: .)
  --config <json-path>      Path to monetization.json config template
  --android-app-id <id>     AdMob Android App ID (defaults to Google Test App ID)
  --ios-app-id <id>         AdMob iOS App ID (defaults to Google Test App ID)
  --min-sdk <int>           Minimum Android SDK version (default: 21)
  --att-message <text>      iOS NSUserTrackingUsageDescription text
  --dry-run                 Preview changes without modifying files
  -h, --help                Show this help message
''');
}
