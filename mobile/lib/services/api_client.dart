import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/app_config.dart';
import '../core/formatters.dart';
import '../data/models.dart';

class ApiException implements Exception {
  const ApiException(this.message, [this.statusCode]);

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _uri(String path) => Uri.parse('${AppConfig.normalizedBase}$path');

  Map<String, String> _headers(String? token, {bool json = true}) {
    final map = <String, String>{};
    if (json) map['Content-Type'] = 'application/json';
    if (token != null && token.isNotEmpty) {
      map['Authorization'] = 'Bearer $token';
    }
    return map;
  }

  Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Respon server tidak valid (${res.statusCode}).', res.statusCode);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        data['error'] as String? ?? 'Permintaan gagal (${res.statusCode}).',
        res.statusCode,
      );
    }
    return data;
  }

  Future<bool> _tryDiscoverServer() async {
    for (final base in AppConfig.candidateUrls) {
      try {
        final res = await _client
            .get(Uri.parse('$base/api/health'))
            .timeout(const Duration(seconds: 2));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          AppConfig.setActiveBaseUrl(base);
          return true;
        }
      } catch (_) {
        // Coba kandidat berikutnya
      }
    }
    return false;
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call) async {
    try {
      final res = await call().timeout(const Duration(seconds: 8));
      return _decode(res);
    } on ApiException {
      rethrow;
    } catch (_) {
      // Koneksi gagal: coba cari otomatis jalur server lain (USB / Wi-Fi LAN / Emulator)
      final found = await _tryDiscoverServer();
      if (found) {
        try {
          final retryRes = await call().timeout(const Duration(seconds: 10));
          return _decode(retryRes);
        } on ApiException {
          rethrow;
        } catch (e) {
          throw ApiException('Koneksi ke ${AppConfig.normalizedBase} gagal: $e');
        }
      }
      throw ApiException(
        'Tidak dapat terhubung ke server (${AppConfig.normalizedBase}). '
        'Pastikan "node src\\server.js" sedang berjalan.',
      );
    }
  }

  // ---------------- Auth ----------------

  Future<({String token, AppUser user})> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    final data = await _send(() => _client.post(
          _uri('/api/auth/register'),
          headers: _headers(null),
          body: jsonEncode({'nama': nama, 'email': email, 'password': password}),
        ));
    return (
      token: data['token'] as String,
      user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<({String token, AppUser user})> login({
    required String email,
    required String password,
  }) async {
    final data = await _send(() => _client.post(
          _uri('/api/auth/login'),
          headers: _headers(null),
          body: jsonEncode({'email': email, 'password': password}),
        ));
    return (
      token: data['token'] as String,
      user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<void> logout(String token) async {
    try {
      await _send(() => _client.post(_uri('/api/auth/logout'), headers: _headers(token)));
    } catch (_) {
      // Tetap hapus sesi lokal meski server tidak terjangkau.
    }
  }

  // ---------------- Profile ----------------

  Future<({AppUser user, ProfileStats stats})> getProfile(String token) async {
    final data = await _send(() => _client.get(_uri('/api/profile'), headers: _headers(token)));
    return (
      user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
      stats: ProfileStats.fromJson(data['stats'] as Map<String, dynamic>),
    );
  }

  Future<AppUser> updateProfile(String token, {required String nama, required String email}) async {
    final data = await _send(() => _client.put(
          _uri('/api/profile'),
          headers: _headers(token),
          body: jsonEncode({'nama': nama, 'email': email}),
        ));
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<void> changePassword(
    String token, {
    required String oldPassword,
    required String newPassword,
  }) async {
    await _send(() => _client.put(
          _uri('/api/profile/password'),
          headers: _headers(token),
          body: jsonEncode({'oldPassword': oldPassword, 'newPassword': newPassword}),
        ));
  }

  Future<AppUser> uploadProfilePhoto(
    String token, {
    required Uint8List photoBytes,
    required String photoFilename,
  }) async {
    final req = http.MultipartRequest('POST', _uri('/api/profile/foto'));
    req.headers.addAll(_headers(token, json: false));
    req.files.add(http.MultipartFile.fromBytes(
      'foto',
      photoBytes,
      filename: photoFilename,
    ));
    try {
      final streamed = await req.send().timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);
      final data = _decode(res);
      return AppUser.fromJson(data['user'] as Map<String, dynamic>);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Tidak dapat mengunggah foto profil.');
    }
  }

  Future<AppUser> deleteProfilePhoto(String token) async {
    final data = await _send(
      () => _client.delete(_uri('/api/profile/foto'), headers: _headers(token)),
    );
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  // ---------------- Home Bundle ----------------

  Future<({
    AppUser user,
    ProfileStats stats,
    List<DaftarBawaan> daftar,
    List<DaftarBawaan> archived,
    List<AppNotification> notifications,
    int unreadCount,
  })> getHomeBundle(String token) async {
    final data = await _send(() => _client.get(_uri('/api/home'), headers: _headers(token)));
    return (
      user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
      stats: ProfileStats.fromJson(data['stats'] as Map<String, dynamic>),
      daftar: (data['daftar'] as List<dynamic>? ?? [])
          .map((e) => DaftarBawaan.fromJson(e as Map<String, dynamic>))
          .toList(),
      archived: (data['archived'] as List<dynamic>? ?? [])
          .map((e) => DaftarBawaan.fromJson(e as Map<String, dynamic>))
          .toList(),
      notifications: (data['notifikasi'] as List<dynamic>? ?? [])
          .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
          .toList(),
      unreadCount: (data['unreadCount'] as num? ?? 0).toInt(),
    );
  }

  // ---------------- Daftar ----------------

  Future<List<DaftarBawaan>> getDaftarList(String token, {bool archived = false}) async {
    final path = archived ? '/api/daftar?archived=true' : '/api/daftar';
    final data = await _send(() => _client.get(_uri(path), headers: _headers(token)));
    return (data['daftar'] as List<dynamic>)
        .map((e) => DaftarBawaan.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<({DaftarBawaan daftar, Anggota me})> getDaftarDetail(String token, int daftarId) async {
    final data = await _send(() => _client.get(_uri('/api/daftar/$daftarId'), headers: _headers(token)));
    return (
      daftar: DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>),
      me: Anggota.fromJson(data['me'] as Map<String, dynamic>),
    );
  }

  Future<DaftarBawaan> createDaftar(
    String token, {
    required String judul,
    String? keterangan,
    DateTime? tanggalBerangkat,
    DateTime? tanggalPulang,
    Uint8List? photoBytes,
    String? photoFilename,
  }) async {
    if (photoBytes != null && photoBytes.isNotEmpty) {
      final req = http.MultipartRequest('POST', _uri('/api/daftar'));
      req.headers.addAll(_headers(token, json: false));
      req.fields['judul'] = judul;
      if (keterangan != null && keterangan.trim().isNotEmpty) {
        req.fields['keterangan'] = keterangan.trim();
      }
      if (tanggalBerangkat != null) {
        req.fields['tanggalBerangkat'] = AppFormatters.toApiDate(tanggalBerangkat);
      }
      if (tanggalPulang != null) {
        req.fields['tanggalPulang'] = AppFormatters.toApiDate(tanggalPulang);
      }
      req.files.add(http.MultipartFile.fromBytes(
        'foto',
        photoBytes,
        filename: photoFilename ?? 'trip.jpg',
      ));
      try {
        final streamed = await req.send().timeout(const Duration(seconds: 20));
        final res = await http.Response.fromStream(streamed);
        final data = _decode(res);
        return DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>);
      } on ApiException {
        rethrow;
      } catch (_) {
        throw const ApiException('Tidak dapat mengunggah foto perjalanan.');
      }
    }

    final data = await _send(() => _client.post(
          _uri('/api/daftar'),
          headers: _headers(token),
          body: jsonEncode({
            'judul': judul,
            'keterangan': keterangan,
            'tanggalBerangkat': tanggalBerangkat == null ? null : AppFormatters.toApiDate(tanggalBerangkat),
            'tanggalPulang': tanggalPulang == null ? null : AppFormatters.toApiDate(tanggalPulang),
          }),
        ));
    return DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>);
  }

  Future<DaftarBawaan> updateDaftar(
    String token,
    int daftarId, {
    String? judul,
    String? keterangan,
    DateTime? tanggalBerangkat,
    DateTime? tanggalPulang,
    bool clearTanggalBerangkat = false,
    bool clearTanggalPulang = false,
    bool? linkAktif,
    Uint8List? photoBytes,
    String? photoFilename,
    bool hapusFoto = false,
  }) async {
    if (photoBytes != null && photoBytes.isNotEmpty) {
      final req = http.MultipartRequest('PUT', _uri('/api/daftar/$daftarId'));
      req.headers.addAll(_headers(token, json: false));
      if (judul != null) req.fields['judul'] = judul;
      if (keterangan != null) req.fields['keterangan'] = keterangan;
      if (clearTanggalBerangkat) {
        req.fields['tanggalBerangkat'] = '';
      } else if (tanggalBerangkat != null) {
        req.fields['tanggalBerangkat'] = AppFormatters.toApiDate(tanggalBerangkat);
      }
      if (clearTanggalPulang) {
        req.fields['tanggalPulang'] = '';
      } else if (tanggalPulang != null) {
        req.fields['tanggalPulang'] = AppFormatters.toApiDate(tanggalPulang);
      }
      if (linkAktif != null) req.fields['linkAktif'] = linkAktif.toString();
      req.files.add(http.MultipartFile.fromBytes(
        'foto',
        photoBytes,
        filename: photoFilename ?? 'trip.jpg',
      ));
      try {
        final streamed = await req.send().timeout(const Duration(seconds: 20));
        final res = await http.Response.fromStream(streamed);
        final data = _decode(res);
        return DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>);
      } on ApiException {
        rethrow;
      } catch (_) {
        throw const ApiException('Tidak dapat mengunggah foto perjalanan.');
      }
    }

    final body = <String, dynamic>{};
    if (judul != null) body['judul'] = judul;
    if (keterangan != null) body['keterangan'] = keterangan;
    if (clearTanggalBerangkat) {
      body['tanggalBerangkat'] = null;
    } else if (tanggalBerangkat != null) {
      body['tanggalBerangkat'] = AppFormatters.toApiDate(tanggalBerangkat);
    }
    if (clearTanggalPulang) {
      body['tanggalPulang'] = null;
    } else if (tanggalPulang != null) {
      body['tanggalPulang'] = AppFormatters.toApiDate(tanggalPulang);
    }
    if (linkAktif != null) body['linkAktif'] = linkAktif;
    if (hapusFoto) body['hapusFoto'] = true;

    final data = await _send(() => _client.put(
          _uri('/api/daftar/$daftarId'),
          headers: _headers(token),
          body: jsonEncode(body),
        ));
    return DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>);
  }

  Future<void> deleteDaftar(String token, int daftarId) async {
    await _send(() => _client.delete(_uri('/api/daftar/$daftarId'), headers: _headers(token)));
  }

  Future<DaftarBawaan> resetKemas(
    String token,
    int daftarId, {
    String mode = 'berangkat',
  }) async {
    final data = await _send(() => _client.post(
          _uri('/api/daftar/$daftarId/reset-kemas'),
          headers: _headers(token),
          body: jsonEncode({'mode': mode}),
        ));
    return DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>);
  }

  Future<DaftarBawaan> setArsipDaftar(String token, int daftarId, {required bool diarsipkan}) async {
    final data = await _send(() => _client.patch(
          _uri('/api/daftar/$daftarId/arsip'),
          headers: _headers(token),
          body: jsonEncode({'diarsipkan': diarsipkan}),
        ));
    return DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>);
  }

  Future<DaftarBawaan> pakaiTemplate(
    String token,
    int templateId, {
    required String judul,
    String? keterangan,
    DateTime? tanggalBerangkat,
    DateTime? tanggalPulang,
  }) async {
    final data = await _send(() => _client.post(
          _uri('/api/daftar/$templateId/pakai-template'),
          headers: _headers(token),
          body: jsonEncode({
            'judul': judul,
            'keterangan': keterangan,
            'tanggalBerangkat': tanggalBerangkat == null ? null : AppFormatters.toApiDate(tanggalBerangkat),
            'tanggalPulang': tanggalPulang == null ? null : AppFormatters.toApiDate(tanggalPulang),
          }),
        ));
    return DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>);
  }

  // ---------------- Notifikasi ----------------

  Future<({List<AppNotification> items, int unreadCount})> getNotifications(String token) async {
    final data = await _send(() => _client.get(_uri('/api/notifikasi'), headers: _headers(token)));
    return (
      items: (data['notifikasi'] as List<dynamic>? ?? [])
          .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
          .toList(),
      unreadCount: (data['unreadCount'] as num? ?? 0).toInt(),
    );
  }

  Future<void> createReminder(
    String token, {
    int? daftarId,
    required String judul,
    required String pesan,
  }) async {
    await _send(() => _client.post(
          _uri('/api/notifikasi/pengingat'),
          headers: _headers(token),
          body: jsonEncode({
            'daftarId': daftarId,
            'judul': judul,
            'pesan': pesan,
          }),
        ));
  }

  Future<void> markNotificationRead(String token, int notifId) async {
    await _send(() => _client.patch(
          _uri('/api/notifikasi/$notifId/baca'),
          headers: _headers(token),
        ));
  }

  Future<void> markAllNotificationsRead(String token) async {
    await _send(() => _client.patch(
          _uri('/api/notifikasi/baca-semua'),
          headers: _headers(token),
        ));
  }

  Future<void> deleteNotification(String token, int notifId) async {
    await _send(() => _client.delete(
          _uri('/api/notifikasi/$notifId'),
          headers: _headers(token),
        ));
  }

  // ---------------- Barang & Foto ----------------

  Future<Barang> addBarang(
    String token,
    int daftarId, {
    required String nama,
    required int jumlah,
    required String kategori,
    String? keterangan,
    Uint8List? photoBytes,
    String? photoFilename,
    bool dariModePulang = false,
  }) async {
    final req = http.MultipartRequest('POST', _uri('/api/daftar/$daftarId/barang'));
    req.headers.addAll(_headers(token, json: false));
    req.fields['nama'] = nama;
    req.fields['jumlah'] = jumlah.toString();
    req.fields['kategori'] = kategori;
    if (dariModePulang) req.fields['dariModePulang'] = 'true';
    if (keterangan != null && keterangan.trim().isNotEmpty) {
      req.fields['keterangan'] = keterangan.trim();
    }
    if (photoBytes != null && photoBytes.isNotEmpty) {
      req.files.add(http.MultipartFile.fromBytes(
        'foto',
        photoBytes,
        filename: photoFilename ?? 'foto.jpg',
      ));
    }

    try {
      final streamed = await req.send().timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);
      final data = _decode(res);
      return Barang.fromJson(data['barang'] as Map<String, dynamic>);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Tidak dapat mengunggah ke server.');
    }
  }

  Future<Barang> updateBarang(
    String token,
    int barangId, {
    required String nama,
    required int jumlah,
    required String kategori,
    String? keterangan,
    Uint8List? photoBytes,
    String? photoFilename,
    bool hapusFoto = false,
  }) async {
    final req = http.MultipartRequest('PUT', _uri('/api/barang/$barangId'));
    req.headers.addAll(_headers(token, json: false));
    req.fields['nama'] = nama;
    req.fields['jumlah'] = jumlah.toString();
    req.fields['kategori'] = kategori;
    req.fields['keterangan'] = keterangan?.trim() ?? '';
    if (hapusFoto) req.fields['hapusFoto'] = 'true';
    if (photoBytes != null && photoBytes.isNotEmpty) {
      req.files.add(http.MultipartFile.fromBytes(
        'foto',
        photoBytes,
        filename: photoFilename ?? 'foto.jpg',
      ));
    }

    try {
      final streamed = await req.send().timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);
      final data = _decode(res);
      return Barang.fromJson(data['barang'] as Map<String, dynamic>);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Tidak dapat mengunggah ke server.');
    }
  }

  Future<void> deleteBarang(String token, int barangId) async {
    await _send(() => _client.delete(_uri('/api/barang/$barangId'), headers: _headers(token)));
  }

  Future<Barang> toggleBawa(String token, int barangId) async {
    final data = await _send(() => _client.patch(
          _uri('/api/barang/$barangId/bawa'),
          headers: _headers(token),
        ));
    return Barang.fromJson(data['barang'] as Map<String, dynamic>);
  }

  Future<Barang> toggleKemas(
    String token,
    int barangId, {
    bool? sudahDikemas,
    String mode = 'berangkat',
  }) async {
    final body = <String, dynamic>{'mode': mode};
    if (sudahDikemas != null) body['sudahDikemas'] = sudahDikemas;
    final data = await _send(() => _client.patch(
          _uri('/api/barang/$barangId/kemas'),
          headers: _headers(token),
          body: jsonEncode(body),
        ));
    return Barang.fromJson(data['barang'] as Map<String, dynamic>);
  }

  // ---------------- Undangan & Tamu ----------------

  Future<InvitePreview> getInvitePreview(String kode) async {
    final data = await _send(() => _client.get(_uri('/api/invite/$kode'), headers: _headers(null)));
    return InvitePreview.fromJson(data['invite'] as Map<String, dynamic>);
  }

  Future<({String tokenAkses, Anggota anggota, DaftarBawaan daftar})> joinInvite(
    String kode, {
    String? userToken,
    String? guestName,
  }) async {
    final data = await _send(() => _client.post(
          _uri('/api/invite/$kode/join'),
          headers: _headers(userToken),
          body: jsonEncode(guestName == null ? {} : {'nama': guestName}),
        ));
    return (
      tokenAkses: data['tokenAkses'] as String,
      anggota: Anggota.fromJson(data['anggota'] as Map<String, dynamic>),
      daftar: DaftarBawaan.fromJson(data['daftar'] as Map<String, dynamic>),
    );
  }
}
