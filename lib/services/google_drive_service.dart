import 'dart:io';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import '../database_helper.dart';

class GoogleDriveService {
  GoogleDriveService._();
  static final GoogleDriveService instance = GoogleDriveService._();

  static const String _backupFileName = 'repair_shop_backup.db';
  static const List<String> _scopes = [drive.DriveApi.driveFileScope];
  static const String _webClientId =
      '933963359928-t9incvqenuadv9pu6gnpdtmb5mf66a50.apps.googleusercontent.com';

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  bool _initialized = false;
  GoogleSignInAccount? _currentUser;
  bool _isBackingUp = false;

  GoogleSignInAccount? get currentUser => _currentUser;
  bool get isSignedIn => _currentUser != null;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await _googleSignIn.initialize(serverClientId: _webClientId);
    _initialized = true;
  }

  /// تسجيل دخول صامت عند فتح التطبيق إذا كان المستخدم قد سجّل مسبقاً
  Future<GoogleSignInAccount?> signInSilently() async {
    try {
      await _ensureInitialized();
      final future = _googleSignIn.attemptLightweightAuthentication();
      _currentUser = future != null ? await future : null;
      return _currentUser;
    } catch (_) {
      return null;
    }
  }

  /// تسجيل الدخول اليدوي بحساب جوجل (يُستدعى من زر في الإعدادات)
  Future<GoogleSignInAccount?> signIn() async {
    try {
      await _ensureInitialized();
      _currentUser = await _googleSignIn.authenticate(scopeHint: _scopes);
      await _currentUser?.authorizationClient.authorizationHeaders(
        _scopes,
        promptIfNecessary: true,
      );
      return _currentUser;
    } catch (e) {
      print('GOOGLE_SIGN_IN_ERROR: $e');
      return null;
    }
  }

  /// تسجيل الخروج
  Future<void> signOut() async {
    await _ensureInitialized();
    await _googleSignIn.signOut();
    _currentUser = null;
  }

  Future<drive.DriveApi?> _getDriveApi({bool silent = true}) async {
    final account = _currentUser ?? await signInSilently();
    if (account == null) return null;

    final headers = await account.authorizationClient.authorizationHeaders(
      _scopes,
      promptIfNecessary: !silent,
    );
    if (headers == null) return null;

    final client = _GoogleAuthClient(headers);
    return drive.DriveApi(client);
  }

  /// رفع قاعدة البيانات واستبدال النسخة السابقة تلقائياً
  Future<bool> backupDatabase({bool silent = false}) async {
    if (_isBackingUp) return false;
    _isBackingUp = true;

    try {
      final driveApi = await _getDriveApi(silent: silent);
      if (driveApi == null) return false;

      final db = await DatabaseHelper.instance.database;
      final dbFile = File(db.path);
      if (!await dbFile.exists()) return false;

      final media = drive.Media(
        dbFile.openRead(),
        await dbFile.length(),
      );

      final existingFiles = await driveApi.files.list(
        q: "name = '$_backupFileName' and trashed = false",
        spaces: 'drive',
        $fields: 'files(id, name)',
      );

      if (existingFiles.files != null && existingFiles.files!.isNotEmpty) {
        final existingId = existingFiles.files!.first.id!;
        await driveApi.files.update(
          drive.File()..name = _backupFileName,
          existingId,
          uploadMedia: media,
        );
      } else {
        await driveApi.files.create(
          drive.File()..name = _backupFileName,
          uploadMedia: media,
        );
      }
      return true;
    } catch (e) {
      print('GOOGLE_DRIVE_BACKUP_ERROR: $e');
      return false;
    } finally {
      _isBackingUp = false;
    }
  }

  /// استعادة آخر نسخة محفوظة من جوجل درايف
  Future<bool> restoreDatabase() async {
    try {
      final driveApi = await _getDriveApi(silent: false);
      if (driveApi == null) return false;

      final existingFiles = await driveApi.files.list(
        q: "name = '$_backupFileName' and trashed = false",
        spaces: 'drive',
        $fields: 'files(id, name)',
      );

      if (existingFiles.files == null || existingFiles.files!.isEmpty) {
        return false;
      }

      final fileId = existingFiles.files!.first.id!;
      final media = await driveApi.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      final db = await DatabaseHelper.instance.database;
      final dbPath = db.path;
      await db.close();

      final dbFile = File(dbPath);
      final sink = dbFile.openWrite();
      await media.stream.pipe(sink);
      await sink.close();

      return true;
    } catch (e) {
      print('GOOGLE_DRIVE_RESTORE_ERROR: $e');
      return false;
    }
  }
}

class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _client.send(request..headers.addAll(_headers));
  }
}