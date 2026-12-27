import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import 'api_client.dart';

class SessionController extends ChangeNotifier {
  SessionController({ApiClient? api}) : api = api ?? ApiClient();

  static const _keyToken = 'barangku_token_sesi';
  static const _keyGuestTokens = 'barangku_guest_tokens';
  static const _keyStartedPacking = 'barangku_started_packing_ids';

  final ApiClient api;

  bool initialized = false;
  bool loading = false;
  String? token;
  AppUser? currentUser;
  ProfileStats stats = const ProfileStats(daftarKamu: 0, diajakTeman: 0, kamuBawa: 0);
  List<DaftarBawaan> daftarList = [];
  List<DaftarBawaan> archivedList = [];
  List<AppNotification> notifications = [];
  int unreadNotifCount = 0;
  Map<int, String> guestTokens = {};
  Set<int> startedPackingIds = {};

  bool get isLoggedIn => token != null && currentUser != null;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString(_keyToken);
    final rawGuests = prefs.getString(_keyGuestTokens);
    if (rawGuests != null) {
      try {
        final decoded = jsonDecode(rawGuests) as Map<String, dynamic>;
        guestTokens = decoded.map((k, v) => MapEntry(int.parse(k), v as String));
      } catch (_) {}
    }
    final rawStarted = prefs.getStringList(_keyStartedPacking);
    if (rawStarted != null) {
      startedPackingIds = rawStarted.map(int.tryParse).whereType<int>().toSet();
    }

    if (token != null) {
      try {
        await refreshHome();
      } catch (_) {
        // Sesi kadaluarsa / server belum siap; biarkan login ulang.
        token = null;
        currentUser = null;
        await prefs.remove(_keyToken);
      }
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    loading = true;
    notifyListeners();
    try {
      final res = await api.login(email: email, password: password);
      token = res.token;
      currentUser = res.user;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyToken, res.token);
      await refreshHome();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> register(String nama, String email, String password) async {
    loading = true;
    notifyListeners();
    try {
      final res = await api.register(nama: nama, email: email, password: password);
      token = res.token;
      currentUser = res.user;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyToken, res.token);
      await refreshHome();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    if (token != null) {
      await api.logout(token!);
    }
    token = null;
    currentUser = null;
    daftarList = [];
    archivedList = [];
    notifications = [];
    unreadNotifCount = 0;
    stats = const ProfileStats(daftarKamu: 0, diajakTeman: 0, kamuBawa: 0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    notifyListeners();
  }

  Future<void> refreshHome() async {
    if (token == null) return;
    final bundle = await api.getHomeBundle(token!);
    currentUser = bundle.user;
    stats = bundle.stats;
    daftarList = bundle.daftar;
    archivedList = bundle.archived;
    notifications = bundle.notifications;
    unreadNotifCount = bundle.unreadCount;
    notifyListeners();
  }

  Future<void> refreshArchive() async {
    if (token == null) return;
    archivedList = await api.getDaftarList(token!, archived: true);
    notifyListeners();
  }

  Future<void> refreshNotifications() async {
    if (token == null) return;
    final notif = await api.getNotifications(token!);
    notifications = notif.items;
    unreadNotifCount = notif.unreadCount;
    notifyListeners();
  }

  Future<void> updateProfile({required String nama, required String email}) async {
    if (token == null) return;
    currentUser = await api.updateProfile(token!, nama: nama, email: email);
    await refreshHome();
  }

  Future<void> changePassword({required String oldPassword, required String newPassword}) async {
    if (token == null) return;
    await api.changePassword(token!, oldPassword: oldPassword, newPassword: newPassword);
  }

  Future<void> uploadProfilePhoto({
    required Uint8List photoBytes,
    required String photoFilename,
  }) async {
    if (token == null) return;
    currentUser = await api.uploadProfilePhoto(
      token!,
      photoBytes: photoBytes,
      photoFilename: photoFilename,
    );
    notifyListeners();
  }

  Future<void> deleteProfilePhoto() async {
    if (token == null) return;
    currentUser = await api.deleteProfilePhoto(token!);
    notifyListeners();
  }

  Future<void> saveGuestToken(int daftarId, String tokenAkses) async {
    guestTokens[daftarId] = tokenAkses;
    final prefs = await SharedPreferences.getInstance();
    final map = guestTokens.map((k, v) => MapEntry(k.toString(), v));
    await prefs.setString(_keyGuestTokens, jsonEncode(map));
    notifyListeners();
  }

  String? tokenForDaftar(int daftarId) => token ?? guestTokens[daftarId];

  bool hasStartedPacking(int daftarId) => startedPackingIds.contains(daftarId);

  Future<void> markPackingStarted(int daftarId) async {
    if (startedPackingIds.contains(daftarId)) return;
    startedPackingIds.add(daftarId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _keyStartedPacking,
      startedPackingIds.map((e) => e.toString()).toList(),
    );
    notifyListeners();
  }
}
