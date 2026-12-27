import '../core/formatters.dart';

class Kategori {
  Kategori._();

  static const perlengkapan = 'Perlengkapan';
  static const elektronik = 'Elektronik';
  static const pakaian = 'Pakaian';
  static const kesehatan = 'Kesehatan';

  static const semua = [perlengkapan, elektronik, pakaian, kesehatan];

  static int urutan(String kategori) {
    final i = semua.indexOf(kategori);
    return i < 0 ? semua.length : i;
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.nama,
    required this.email,
    required this.dibuat,
    this.fotoProfil,
  });

  final int id;
  final String nama;
  final String email;
  final String? fotoProfil;
  final DateTime dibuat;

  String get inisial => AppFormatters.inisial(nama);

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: (json['id'] as num).toInt(),
        nama: json['nama'] as String,
        email: json['email'] as String,
        fotoProfil: json['fotoProfil'] as String?,
        dibuat: DateTime.parse(json['dibuat'] as String),
      );
}

class ProfileStats {
  const ProfileStats({
    required this.daftarKamu,
    required this.diajakTeman,
    required this.kamuBawa,
  });

  final int daftarKamu;
  final int diajakTeman;
  final int kamuBawa;

  factory ProfileStats.fromJson(Map<String, dynamic> json) => ProfileStats(
        daftarKamu: (json['daftarKamu'] as num? ?? 0).toInt(),
        diajakTeman: (json['diajakTeman'] as num? ?? 0).toInt(),
        kamuBawa: (json['kamuBawa'] as num? ?? 0).toInt(),
      );
}

class Pembawa {
  const Pembawa({
    required this.nama,
    required this.token,
    required this.dipilih,
  });

  final String nama;
  final String token;
  final DateTime dipilih;

  String get inisial => AppFormatters.inisial(nama);

  factory Pembawa.fromJson(Map<String, dynamic> json) => Pembawa(
        nama: json['nama'] as String,
        token: json['token'] as String,
        dipilih: DateTime.parse(json['dipilih'] as String),
      );
}

class Anggota {
  const Anggota({
    required this.id,
    required this.daftarId,
    required this.namaTampil,
    required this.peran,
    required this.tokenAkses,
    required this.bergabung,
    this.userId,
  });

  final int id;
  final int daftarId;
  final int? userId;
  final String namaTampil;
  final String peran;
  final String tokenAkses;
  final DateTime bergabung;

  bool get isPemilik => peran == 'pemilik';
  bool get isTamu => userId == null;
  String get inisial => AppFormatters.inisial(namaTampil);

  factory Anggota.fromJson(Map<String, dynamic> json) => Anggota(
        id: (json['id'] as num).toInt(),
        daftarId: (json['daftarId'] as num).toInt(),
        userId: (json['userId'] as num?)?.toInt(),
        namaTampil: json['namaTampil'] as String,
        peran: json['peran'] as String,
        tokenAkses: json['tokenAkses'] as String? ?? '',
        bergabung: DateTime.parse(json['bergabung'] as String),
      );
}

class Barang {
  const Barang({
    required this.id,
    required this.daftarId,
    required this.nama,
    required this.jumlah,
    required this.kategori,
    required this.sudahDikemas,
    this.sudahDikemasPulang = false,
    required this.diubah,
    this.keterangan,
    this.foto,
    this.pembawa,
  });

  final int id;
  final int daftarId;
  final String nama;
  final int jumlah;
  final String kategori;
  final String? keterangan;
  final String? foto;
  final bool sudahDikemas;
  final bool sudahDikemasPulang;
  final DateTime diubah;
  final Pembawa? pembawa;

  factory Barang.fromJson(Map<String, dynamic> json) => Barang(
        id: (json['id'] as num).toInt(),
        daftarId: (json['daftarId'] as num).toInt(),
        nama: json['nama'] as String,
        jumlah: (json['jumlah'] as num).toInt(),
        kategori: json['kategori'] as String,
        keterangan: json['keterangan'] as String?,
        foto: json['foto'] as String?,
        sudahDikemas: json['sudahDikemas'] as bool? ?? false,
        sudahDikemasPulang: json['sudahDikemasPulang'] as bool? ?? false,
        diubah: DateTime.parse(json['diubah'] as String),
        pembawa: json['pembawa'] == null
            ? null
            : Pembawa.fromJson(json['pembawa'] as Map<String, dynamic>),
      );
}

class DaftarBawaan {
  const DaftarBawaan({
    required this.id,
    required this.judul,
    required this.kodeBagikan,
    required this.linkAktif,
    this.diarsipkan = false,
    this.fotoPerjalanan,
    required this.dibuat,
    required this.anggota,
    required this.barang,
    this.keterangan,
    this.tanggalBerangkat,
    this.tanggalPulang,
  });

  final int id;
  final String judul;
  final String? keterangan;
  final DateTime? tanggalBerangkat;
  final DateTime? tanggalPulang;
  final String kodeBagikan;
  final bool linkAktif;
  final bool diarsipkan;
  final String? fotoPerjalanan;
  final DateTime dibuat;
  final List<Anggota> anggota;
  final List<Barang> barang;

  int get totalBarang => barang.length;
  int get jumlahDibawa => barang.where((e) => e.pembawa != null).length;
  int get jumlahBelumDibawa => totalBarang - jumlahDibawa;
  int get jumlahDikemas => barang.where((e) => e.sudahDikemas).length;
  int get jumlahDikemasPulang => barang.where((e) => e.sudahDikemasPulang).length;
  int get jumlahAnggota => anggota.length;
  bool get semuaDikemas => totalBarang > 0 && jumlahDikemas == totalBarang;
  bool get semuaDikemasPulang => totalBarang > 0 && jumlahDikemasPulang == totalBarang;

  double get progresDibawa => totalBarang == 0 ? 0 : jumlahDibawa / totalBarang;
  double get progresDikemas => totalBarang == 0 ? 0 : jumlahDikemas / totalBarang;
  double get progresDikemasPulang => totalBarang == 0 ? 0 : jumlahDikemasPulang / totalBarang;

  Anggota? get pemilik {
    for (final a in anggota) {
      if (a.isPemilik) return a;
    }
    return null;
  }

  List<Anggota> get teman => anggota.where((a) => !a.isPemilik).toList();

  Anggota? anggotaUntukUser(int? userId) {
    if (userId == null) return null;
    for (final a in anggota) {
      if (a.userId == userId) return a;
    }
    return null;
  }

  int jumlahDibawaToken(String? token) {
    if (token == null) return 0;
    return barang.where((b) => b.pembawa?.token == token).length;
  }

  Map<String, List<Barang>> get barangPerKategori {
    final map = <String, List<Barang>>{};
    for (final item in barang) {
      map.putIfAbsent(item.kategori, () => []).add(item);
    }
    final entries = map.entries.toList()
      ..sort((a, b) => Kategori.urutan(a.key).compareTo(Kategori.urutan(b.key)));
    return {for (final e in entries) e.key: e.value};
  }

  factory DaftarBawaan.fromJson(Map<String, dynamic> json) => DaftarBawaan(
        id: (json['id'] as num).toInt(),
        judul: json['judul'] as String,
        keterangan: json['keterangan'] as String?,
        tanggalBerangkat: json['tanggalBerangkat'] == null
            ? null
            : DateTime.parse(json['tanggalBerangkat'] as String),
        tanggalPulang: json['tanggalPulang'] == null
            ? null
            : DateTime.parse(json['tanggalPulang'] as String),
        kodeBagikan: json['kodeBagikan'] as String,
        linkAktif: json['linkAktif'] as bool? ?? true,
        diarsipkan: json['diarsipkan'] as bool? ?? false,
        fotoPerjalanan: json['fotoPerjalanan'] as String?,
        dibuat: DateTime.parse(json['dibuat'] as String),
        anggota: (json['anggota'] as List<dynamic>? ?? [])
            .map((e) => Anggota.fromJson(e as Map<String, dynamic>))
            .toList(),
        barang: (json['barang'] as List<dynamic>? ?? [])
            .map((e) => Barang.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.judul,
    required this.pesan,
    required this.tipe,
    required this.sudahDibaca,
    required this.dibuat,
    this.daftarId,
  });

  final int id;
  final int? daftarId;
  final String judul;
  final String pesan;
  final String tipe;
  final bool sudahDibaca;
  final DateTime dibuat;

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: (json['id'] as num).toInt(),
        daftarId: (json['daftarId'] as num?)?.toInt(),
        judul: json['judul'] as String,
        pesan: json['pesan'] as String,
        tipe: json['tipe'] as String? ?? 'info',
        sudahDibaca: json['sudahDibaca'] as bool? ?? false,
        dibuat: DateTime.parse(json['dibuat'] as String),
      );
}

class InvitePreview {
  const InvitePreview({
    required this.id,
    required this.judul,
    required this.kodeBagikan,
    required this.pemilikNama,
    required this.totalBarang,
    required this.anggotaNama,
    this.keterangan,
    this.tanggalBerangkat,
    this.tanggalPulang,
  });

  final int id;
  final String judul;
  final String? keterangan;
  final DateTime? tanggalBerangkat;
  final DateTime? tanggalPulang;
  final String kodeBagikan;
  final String pemilikNama;
  final int totalBarang;
  final List<String> anggotaNama;

  factory InvitePreview.fromJson(Map<String, dynamic> json) => InvitePreview(
        id: (json['id'] as num).toInt(),
        judul: json['judul'] as String,
        keterangan: json['keterangan'] as String?,
        tanggalBerangkat: json['tanggalBerangkat'] == null
            ? null
            : DateTime.parse(json['tanggalBerangkat'] as String),
        tanggalPulang: json['tanggalPulang'] == null
            ? null
            : DateTime.parse(json['tanggalPulang'] as String),
        kodeBagikan: json['kodeBagikan'] as String,
        pemilikNama: json['pemilikNama'] as String? ?? 'Teman',
        totalBarang: (json['totalBarang'] as num? ?? 0).toInt(),
        anggotaNama: (json['anggota'] as List<dynamic>? ?? [])
            .map((e) => (e as Map<String, dynamic>)['namaTampil'] as String)
            .toList(),
      );
}
