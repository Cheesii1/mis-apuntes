import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A newer version of this app, published in its own GitHub repository.
class const GnRelease({
  required final int build,

  /// Where to download the installer for this device.
  required final String url,
  required final String notes,
});

/// Updates this copy of the app from its own releases, not from Saber's.
abstract class GnSelfUpdate {
  static final log = Logger('GnSelfUpdate');

  static const repository = String.fromEnvironment(
    'MIS_REPO',
    defaultValue: 'Cheesii1/mis-apuntes',
  );

  /// The number of this build. 0 (never update) unless the build sets it.
  static const installedBuild = int.fromEnvironment('MIS_BUILD');

  static final _latest = Uri.parse(
    'https://api.github.com/repos/$repository/releases/latest',
  );

  static const _extensions = {
    TargetPlatform.android: '.apk',
    TargetPlatform.windows: '.exe',
  };

  /// The release described by [apiResponse], if it has an installer
  /// for [platform].
  static GnRelease? parse(String apiResponse, TargetPlatform platform) {
    final extension = _extensions[platform];
    if (extension == null) return null;
    try {
      final json = jsonDecode(apiResponse) as Map<String, dynamic>;
      final tag = RegExp(r'^build-(\d+)$').firstMatch('${json['tag_name']}');
      if (tag == null) return null;
      for (final asset in json['assets'] as List) {
        if (!(asset['name'] as String).endsWith(extension)) continue;
        return GnRelease(
          build: int.parse(tag[1]!),
          url: asset['browser_download_url'] as String,
          notes: json['body'] as String? ?? '',
        );
      }
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    return null;
  }

  /// The newest release, or null if there is nothing newer than this build.
  static Future<GnRelease?> check({
    http.Client? client,
    int installed = installedBuild,
    TargetPlatform? platform,
  }) async {
    if (installed <= 0) return null;
    try {
      return await lookForNewer(
        client: client,
        installed: installed,
        platform: platform,
      );
    } catch (e) {
      log.info('Could not look for updates: $e');
      return null;
    }
  }

  /// Like [check], but throws if it could not be looked up.
  static Future<GnRelease?> lookForNewer({
    http.Client? client,
    int installed = installedBuild,
    TargetPlatform? platform,
  }) async {
    final response = client == null
        ? await http.get(_latest)
        : await client.get(_latest);
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    final release = parse(response.body, platform ?? defaultTargetPlatform);
    return release != null && release.build > installed ? release : null;
  }

  /// Downloads the installer of [release], calling [onProgress] with 0 to 1.
  static Future<File> download(
    GnRelease release, {
    required ValueChanged<double> onProgress,
  }) async {
    final folder = await getTemporaryDirectory();
    final file = File(p.join(folder.path, p.basename(release.url)));
    final client = http.Client();
    try {
      final response = await client.send(
        http.Request('GET', Uri.parse(release.url)),
      );
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final total = response.contentLength ?? 0;
      var received = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress(received / total);
        }
      } finally {
        await sink.close();
      }
      if (total > 0 && received != total) {
        throw const HttpException('The download was cut off');
      }
      return file;
    } finally {
      client.close();
    }
  }

  /// Starts the installer. On Windows the app closes so it can be replaced,
  /// and the installer opens it again; Android asks to confirm the update.
  static Future<bool> install(File installer) async {
    if (Platform.isWindows) {
      await Process.start(installer.path, [
        '/SILENT',
        '/CLOSEAPPLICATIONS',
      ], mode: ProcessStartMode.detached);
      exit(0);
    }
    final result = await OpenFile.open(
      installer.path,
      type: 'application/vnd.android.package-archive',
    );
    return result.type == ResultType.done;
  }
}
