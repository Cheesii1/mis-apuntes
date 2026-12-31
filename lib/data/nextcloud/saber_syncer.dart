import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:abstract_sync/abstract_sync.dart';
import 'package:collection/collection.dart';
import 'package:encrypt/encrypt.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:nextcloud/nextcloud.dart';
import 'package:nextcloud/webdav.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/nextcloud/errors.dart';
import 'package:saber/data/nextcloud/nextcloud_client_extension.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:worker_manager/worker_manager.dart';

final syncer = Syncer<SaberSyncInterface, SaberSyncFile, File, WebDavFile>(
  const SaberSyncInterface(),
  failureTimeout: const Duration(seconds: 4),
);

class const SaberSyncInterface()
    extends AbstractSyncInterface<SaberSyncFile, File, WebDavFile> {
  static final log = Logger('SaberSyncInterface');

  @override
  bool areRemoteFilesEqual(WebDavFile a, WebDavFile b) => a.path == b.path;

  @override
  bool areLocalFilesEqual(File a, File b) => a.path == b.path;

  @override
  Future<List<SaberSyncFile>> findLocalChanges() async {
    for (var tries = 0; tries < 10 && remoteFiles.isEmpty; ++tries) {
      // Wait for [findRemoteChanges] to populate [remoteFiles]
      await Future.delayed(const Duration(milliseconds: 200));
    }

    final syncFiles = <SaberSyncFile>[];
    await for (final localFile in FileManager.getRootDirectory().list(
      recursive: true,
    )) {
      if (localFile is! File) continue;

      final syncFile = await getSyncFileFromLocalFile(localFile);

      final bestFile = await getBestFile(
        syncFile,
        onLocalFileNotFound: .local,
        onEqualFiles: .remote,
      );
      switch (bestFile) {
        case .local:
          syncFiles.add(syncFile);
        case .remote:
          // Remote file is newer, do nothing
          break;
      }
    }
    return syncFiles;
  }

  @override
  Future<List<SaberSyncFile>> findRemoteChanges() async {
    final client = SaberSyncInterface.client;
    if (client == null) return const [];

    remoteFiles = await findRemoteFiles();
    if (remoteFiles.isEmpty) return const [];

    final List<SaberSyncFile> changedFiles = await Future.wait(
      remoteFiles.map((remoteFile) async {
        final SaberSyncFile syncFile;
        try {
          syncFile = await getSyncFileFromRemoteFile(remoteFile);
        } catch (e, st) {
          log.warning('Failed to get sync file from remote file: $e', e, st);
          return null;
        }

        final bestFile = await getBestFile(
          syncFile,
          onLocalFileNotFound: .remote,
          onEqualFiles: .local,
        );
        switch (bestFile) {
          case .local:
            // Local file is newer, do nothing
            return null;
          case .remote:
            // Remote file is newer or doesn't exist locally

            final remotelyDeleted = syncFile.remoteFile!.size! <= 0;
            final locallyDeleted = stows.fileSyncAlreadyDeleted.value.contains(
              syncFile.relativeLocalPath,
            );
            if (remotelyDeleted && locallyDeleted) break;

            return syncFile;
        }
      }),
    ).then((list) => list.nonNulls.toList());

    // Prioritize note.sbn2.p over note.sbn2 (so the preview is updated first)
    final previewSyncFiles = changedFiles
        .where((syncFile) => syncFile.localFile.path.endsWith('.p'))
        .toList(growable: false);
    for (final previewSyncFile in previewSyncFiles) {
      final previewSyncFileIndex = changedFiles.indexOf(previewSyncFile);
      final mainSyncFileIndex = changedFiles.indexWhere(
        (syncFile) =>
            syncFile.localFile.path ==
            previewSyncFile.localFile.path.substring(
              0,
              previewSyncFile.localFile.path.length - 2,
            ),
      );
      if (previewSyncFileIndex <= -1 || mainSyncFileIndex <= -1) continue;

      if (previewSyncFileIndex >= mainSyncFileIndex) {
        changedFiles
          ..removeAt(previewSyncFileIndex)
          ..insert(mainSyncFileIndex, previewSyncFile);
      } else {
        changedFiles
          ..removeAt(previewSyncFileIndex)
          ..insert(mainSyncFileIndex - 1, previewSyncFile);
      }
    }

    return changedFiles;
  }

  @override
  Future<SaberSyncFile> getSyncFileFromLocalFile(File localFile) async {
    final relativePath = localFile.path
        .substring(FileManager.documentsDirectory.length)
        // Compensate for Windows using backslashes
        .replaceAll(Platform.pathSeparator, '/');

    assert(relativePath.startsWith('/'));
    final remotePath = remotePathOf(await encryptPath(client, relativePath));

    final remoteFile = await getWebDavFile(remotePath);

    return SaberSyncFile(
      remoteFile: remoteFile,
      remotePath: remotePath,
      localFile: localFile,
    );
  }

  @override
  Future<SaberSyncFile> getSyncFileFromRemoteFile(WebDavFile remoteFile) async {
    final relativeLocalPath = await decryptPath(client!, remoteFile.path.path);
    if (relativeLocalPath == null)
      throw Exception('Decryption failed for ${remoteFile.path.path}');
    final localFile = FileManager.getFile(relativeLocalPath);

    return SaberSyncFile(remoteFile: remoteFile, localFile: localFile);
  }

  @override
  Future<Uint8List> downloadRemoteFile(SaberSyncFile file) async {
    if (file.localFile.path.endsWith(NextcloudClientExtension.configFileName)) {
      // Config file changed
      try {
        _client!.loadEncryptionKey(generateKeyIfMissing: false);
      } on EncLoginFailure {
        // enc password has changed since the user last logged in, so log out
        stows.encPassword.value = '';
        stows.key.value = '';
        stows.iv.value = '';
      }
      return Uint8List(0);
    } else if (file.remoteFile?.size == 0) {
      // Deleted file, handle in [writeLocalFile]
      return Uint8List(0);
    }

    final client = SaberSyncInterface.client;
    if (client == null)
      throw Exception('Tried to download file without being logged in');

    return await client.webdav.get(PathUri.parse(file.remotePath));
  }

  @override
  Future<void> writeLocalFile(
    SaberSyncFile file,
    // ignore: avoid_renaming_method_parameters
    Uint8List encryptedBytes, {
    @visibleForTesting bool awaitWrite = false,
  }) async {
    if (file.localFile.path == NextcloudClientExtension.configFileName) {
      // Config file changed, already handled in [downloadRemoteFile]
      return;
    }

    if (encryptedBytes.isEmpty) {
      // Remote file was deleted
      await FileManager.deleteFile(file.relativeLocalPath, alsoUpload: false);
      stows.fileSyncAlreadyDeleted.value.add(file.relativeLocalPath);
      stows.fileSyncAlreadyDeleted.notifyListeners();
      return;
    }

    final client = SaberSyncInterface.client;
    if (client == null)
      throw Exception('Tried to decrypt file without being logged in');

    final encrypter = client.encrypter;
    final iv = IV.fromBase64(stows.iv.value);

    final decryptedData = await workerManager.execute(
      file.localFile.path.endsWith(Editor.extensionOldJson)
          ? () async {
              final encrypted = utf8.decode(encryptedBytes.cast<int>());
              final decrypted = encrypter.decrypt64(encrypted, iv: iv);
              return utf8.encode(decrypted);
            }
          : () async {
              final encrypted = Encrypted(encryptedBytes);
              final decrypted = encrypter.decryptBytes(encrypted, iv: iv);
              return Uint8List.fromList(decrypted);
            },
      priority: WorkPriority.highRegular,
    );
    assert(
      decryptedData.isNotEmpty,
      'Decrypted data is empty but encryptedBytes.length is ${encryptedBytes.length}',
    );
    await FileManager.writeFile(
      file.relativeLocalPath,
      decryptedData,
      awaitWrite: awaitWrite,
      alsoUpload: false,
      // Local file should have the same last modified date as remote
      lastModified: file.remoteFile?.lastModified,
    );
  }

  @override
  Future<Uint8List> readLocalFile(SaberSyncFile file) async {
    final decryptedBytes = file.localFile.existsSync()
        ? await file.localFile.readAsBytes()
        : Uint8List(0);
    if (decryptedBytes.isEmpty) {
      // deleted file, handle in [uploadRemoteFile]
      return decryptedBytes;
    }

    final client = SaberSyncInterface.client;
    if (client == null)
      throw Exception('Tried to encrypt file without being logged in');

    final encrypter = client.encrypter;
    final iv = IV.fromBase64(stows.iv.value);

    final encryptedData = await workerManager.execute(
      file.localFile.path.endsWith(Editor.extensionOldJson)
          ? () async {
              final decrypted = utf8.decode(decryptedBytes);
              final encrypted = encrypter.encrypt(decrypted, iv: iv);
              return utf8.encode(encrypted.base64);
            }
          : () async {
              final decrypted = decryptedBytes;
              final encrypted = encrypter.encryptBytes(decrypted, iv: iv);
              return encrypted.bytes;
            },
      priority: WorkPriority.highRegular,
    );

    return encryptedData;
  }

  @override
  Future<void> uploadRemoteFile(
    SaberSyncFile file,
    // ignore: avoid_renaming_method_parameters
    Uint8List encryptedBytes,
  ) async {
    DateTime lastModified;
    try {
      lastModified = file.localFile.lastModifiedSync();
    } on FileSystemException {
      lastModified = DateTime.now();
    }
    final resyncDate = _inSeconds(stows.fileSyncResyncEverythingDate.value);
    if (lastModified.isBefore(resyncDate)) lastModified = resyncDate;

    final client = SaberSyncInterface.client;
    if (client == null)
      throw Exception('Tried to upload file without being logged in');

    await _makeFoldersFor(client, file.remotePath);
    await client.webdav.put(
      encryptedBytes,
      PathUri.parse(file.remotePath),
      lastModified: lastModified,
    );
  }

  /// A long name is kept in folders, which have to be there first.
  static Future<void> _makeFoldersFor(
    NextcloudClient client,
    String remotePath,
  ) async {
    // the first one is the folder of the app, which is already there
    final parts = remotePath.split('/');
    for (var i = 2; i < parts.length; i++) {
      try {
        await client.webdav.mkcol(PathUri.parse(parts.take(i).join('/')));
      } on DynamiteStatusCodeException catch (e) {
        if (e.statusCode != HttpStatus.methodNotAllowed) rethrow;
      }
    }
  }

  static NextcloudClient? _client;
  static NextcloudClient? get client {
    if (_client?.authentications?.isEmpty ?? true) {
      _client = NextcloudClientExtension.withSavedDetails();
    }
    return _client;
  }

  /// A list of remote files from server,
  /// used to speed up [getSyncFileFromLocalFile].
  ///
  /// This is set in [findRemoteFiles], and may be empty
  /// or incomplete if [findRemoteFiles] has not been called recently.
  static var remoteFiles = <WebDavFile>{};

  /// A cache map to encrypt file paths.
  /// e.g. '/path/to/file.sbn2' -> 'L3BhdGgvdG8vZmlsZS5zYm4y'
  ///
  /// Use [encryptPath] to encrypt a path instead of accessing this directly.
  static final _encryptMap = <String, String>{};

  /// A cache map to decrypt file paths.
  /// e.g. 'L3BhdGgvdG8vZmlsZS5zYm4y' -> '/path/to/file.sbn2'
  ///
  /// Use [decryptPath] to decrypt a path instead of accessing this directly.
  static final _decryptMap = <String, String>{};

  /// As if the app had just started.
  @visibleForTesting
  static void forgetRemote() {
    _client = null;
    remoteFiles = {};
    _encryptMap.clear();
    _decryptMap.clear();
  }

  static Future<Set<WebDavFile>> findRemoteFiles() async {
    final client = SaberSyncInterface.client;
    if (client == null) return {};

    try {
      return await _listFiles(
        client,
        PathUri.parse(FileManager.appRootDirectoryPrefix),
      );
    } on DynamiteStatusCodeException catch (e, st) {
      if (e.statusCode == HttpStatus.notFound) {
        log.info('findRemoteFiles: Creating app directory', e, st);
        await client.webdav.mkcol(
          PathUri.parse(FileManager.appRootDirectoryPrefix),
        );
        log.info('findRemoteFiles: Generating config');
        await client
            .getConfig()
            .then((config) => client.generateConfig(config: config))
            .then((config) => client.setConfig(config));
        return {};
      } else {
        log.severe('Failed to get list of remote files: $e', e, st);
        if (kDebugMode) rethrow;
        return {};
      }
    } on SocketException catch (e, st) {
      log.warning('findRemoteFiles: Network error: $e', e, st);
      return {};
    } catch (e, st) {
      log.severe('findRemoteFiles: Unknown error: $e', e, st);
      if (kDebugMode) rethrow;
      return {};
    }
  }

  /// The files in [folder], with those of long names, which are in folders.
  static Future<Set<WebDavFile>> _listFiles(
    NextcloudClient client,
    PathUri folder,
  ) async {
    String trimmed(PathUri path) =>
        path.pathSegments.where((part) => part.isNotEmpty).join('/');

    final entries = await client.webdav
        .propfind(
          folder,
          prop: const WebDavPropWithoutValues.fromBools(
            davGetcontentlength: true,
            davGetlastmodified: true,
          ),
        )
        .then((multistatus) => multistatus.toWebDavFiles());

    final files = <WebDavFile>{};
    for (final entry in entries) {
      final path = trimmed(entry.path);
      // the folder itself is listed too
      if (path == trimmed(folder)) continue;

      if (!entry.isDirectory) {
        files.add(entry);
      } else if (_isNamePiece(path.substring(path.lastIndexOf('/') + 1))) {
        try {
          files.addAll(await _listFiles(client, PathUri.parse(path)));
        } on DynamiteStatusCodeException catch (e, st) {
          log.warning('Failed to list $path: $e', e, st);
        }
      }
    }
    return files;
  }

  /// The most the server takes in the name of a file.
  static const _maxNameLength = 250;

  /// The length of the pieces a longer name is cut into.
  static const _pieceLength = 200;

  static final _hex = RegExp(r'^[0-9a-f]+$');

  static bool _isNamePiece(String name) =>
      name.length == _pieceLength && _hex.hasMatch(name);

  /// Where the file of an encrypted path is on the server.
  ///
  /// It is a file in the folder of the app, named after it, as it always was.
  /// A name too long for that is cut into folders: versions from before this
  /// could not upload those files, and skip the folders.
  static String remotePathOf(String encryptedName) {
    const app = FileManager.appRootDirectoryPrefix;
    if (encryptedName.length + encExtension.length <= _maxNameLength) {
      return '$app/$encryptedName$encExtension';
    }
    final pieces = [
      for (var i = 0; i < encryptedName.length; i += _pieceLength)
        encryptedName.substring(i, min(i + _pieceLength, encryptedName.length)),
    ];
    return '$app/${pieces.join('/')}$encExtension';
  }

  static Future<String> encryptPath(
    NextcloudClient? client,
    String path,
  ) async {
    if (_encryptMap.containsKey(path)) return _encryptMap[path]!;

    if (client == null)
      throw Exception('Tried to encrypt path without being logged in');

    final encrypter = client.encrypter;
    final iv = IV.fromBase64(stows.iv.value);

    final encrypted = await workerManager.execute(
      () => encrypter.encrypt(path, iv: iv).base16,
      priority: WorkPriority.veryHigh,
    );

    _encryptMap[path] = encrypted;
    _decryptMap[encrypted] = path;
    return encrypted;
  }

  static Future<String?> decryptPath(
    NextcloudClient? client,
    String path,
  ) async {
    // Ignore README.md and other ignored files
    if (_ignoredFiles.any(path.endsWith)) return null;

    final String encryptedName;
    if (path.endsWith(encExtension)) {
      // File name without extension, put back together if it is in folders
      final parts = path
          .substring(0, path.length - encExtension.length)
          .split('/');
      var first = parts.length - 1;
      while (first > 0 && _isNamePiece(parts[first - 1])) {
        first--;
      }
      encryptedName = parts.sublist(first).join();
    } else if (path.endsWith(NextcloudClientExtension.configFileUri.path)) {
      // Config file is a special case, it's not encrypted
      return '/${NextcloudClientExtension.configFileName}';
    } else {
      log.info('remote file not in recognised encrypted format: $path');
      return null;
    }

    if (_decryptMap.containsKey(encryptedName))
      return _decryptMap[encryptedName]!;

    if (client == null)
      throw Exception('Tried to decrypt path without being logged in');

    final encrypter = client.encrypter;
    final iv = IV.fromBase64(stows.iv.value);

    var decrypted = await workerManager.execute(
      () => encrypter.decrypt16(encryptedName, iv: iv),
      priority: WorkPriority.veryHigh,
    );

    // Mitigates a bug where files got imported starting with `null/` instead of `/`.
    if (decrypted.startsWith('null/')) {
      decrypted = decrypted.substring('null/'.length - 1);
    }

    _encryptMap[decrypted] = encryptedName;
    _decryptMap[encryptedName] = decrypted;
    return decrypted;
  }

  /// The server keeps dates in whole seconds, so they are compared that way.
  static DateTime _inSeconds(DateTime date) =>
      DateTime.fromMillisecondsSinceEpoch(
        date.millisecondsSinceEpoch ~/ 1000 * 1000,
        isUtc: date.isUtc,
      );

  /// Returns the best file to keep, local or remote.
  ///
  /// If the local file doesn't exist, [onLocalFileNotFound] is returned.
  ///
  /// If the remote and local files have the same last modified date,
  /// [onEqualFiles] is returned.
  static Future<BestFile> getBestFile(
    SaberSyncFile file, {
    required BestFile onLocalFileNotFound,
    required BestFile onEqualFiles,
    bool preferCache = true,
  }) async {
    if (!file.localFile.existsSync()) {
      // We either have a new remote file or a deleted local file
      return onLocalFileNotFound;
    }

    // get remote file
    file.remoteFile = await _getWebDavFileStatic(
      file.remotePath,
      preferCache: preferCache,
    );
    if (file.remoteFile == null) {
      // Remote file doesn't exist, keep local
      return .local;
    }

    final lastModifiedRemote = file.remoteFile!.lastModified;
    if (lastModifiedRemote == null) {
      // Remote file doesn't exist, keep local
      return .local;
    } else if (lastModifiedRemote.isBefore(
      _inSeconds(stows.fileSyncResyncEverythingDate.value),
    )) {
      // If we've prompted a full resync at [resyncEverythingDate],
      // keep the local file if it was modified before [resyncEverythingDate]
      return .local;
    }

    // File exists locally, check if it's newer than the remote file
    final lastModifiedLocal = _inSeconds(file.localFile.lastModifiedSync());
    if (lastModifiedRemote.difference(lastModifiedLocal).abs() <
        const Duration(milliseconds: 500)) {
      return onEqualFiles;
    } else if (lastModifiedRemote.isAfter(lastModifiedLocal)) {
      return .remote;
    } else {
      return .local;
    }
  }

  Future<WebDavFile?> getWebDavFile(
    String remotePath, {
    bool preferCache = true,
  }) => _getWebDavFileStatic(remotePath, preferCache: preferCache);

  static Future<WebDavFile?> _getWebDavFileStatic(
    String remotePath, {
    bool preferCache = true,
  }) async {
    final cachedWebDavFile = remoteFiles.firstWhereOrNull(
      (remoteFile) => remoteFile.path.path == remotePath,
    );
    if (preferCache && cachedWebDavFile != null) return cachedWebDavFile;

    final webDavFile = await _getWebDavFileUncached(remotePath);
    if (webDavFile != null) {
      remoteFiles
        ..remove(cachedWebDavFile)
        ..add(webDavFile);
    }
    return webDavFile ?? cachedWebDavFile;
  }

  static Future<WebDavFile?> _getWebDavFileUncached(String remotePath) async {
    final client = SaberSyncInterface.client;
    if (client == null) return null;

    try {
      return await client.webdav
          .propfind(
            PathUri.parse(remotePath),
            prop: const WebDavPropWithoutValues.fromBools(
              davGetcontentlength: true,
              davGetlastmodified: true,
            ),
          )
          .then((multistatus) => multistatus.toWebDavFiles().first);
    } catch (e, st) {
      log.fine('Remote file not found for $remotePath: $e', e, st);
    }

    return null;
  }

  /// the file extension of an encrypted base64 note
  static const encExtension = '.sbe';

  /// List of files to ignore on the server.
  /// Prefixed with a slash so we can use [filePath.endsWith]
  static const _ignoredFiles = <String>['/Readme.md'];
}

class SaberSyncFile extends AbstractSyncFile<File, WebDavFile> {
  late final relativeLocalPath = localFile.path.substring(
    FileManager.documentsDirectory.length,
  );

  late String remotePath;

  new({required super.remoteFile, String? remotePath, required super.localFile})
    : assert(
        remotePath != null || remoteFile != null,
        'At least one of remotePath or remoteFile must be provided',
      ) {
    this.remotePath = remotePath ?? remoteFile!.path.path;
  }

  static Future<SaberSyncFile> relative(String relativeFilePath) {
    final localFile = FileManager.getFile(relativeFilePath);
    return const SaberSyncInterface().getSyncFileFromLocalFile(localFile);
  }

  @override
  String toString() =>
      'SaberSyncFile(local: $relativeLocalPath, remote: $remotePath)';

  @override
  bool operator ==(Object other) =>
      other is SaberSyncFile && other.localFile.path == localFile.path;

  @override
  int get hashCode => localFile.path.hashCode;
}

extension SaberSyncerComponent on SyncerComponent {
  Future<bool> enqueueRel(String relativeFilePath) async {
    if (!stows.loggedIn) return false;

    final syncFile = await SaberSyncFile.relative(relativeFilePath);
    return enqueue(syncFile: syncFile);
  }
}

enum BestFile { local, remote }
