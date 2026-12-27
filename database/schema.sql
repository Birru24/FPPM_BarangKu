-- =============================================================
-- BarangKu: Daftar Barang Bersama — Skema Database SQL Server
-- Sesuai ERD pada Rancangan_PemrogramanMobile_25.11.6301.pdf
-- =============================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF DB_ID(N'BarangKuDB') IS NULL
BEGIN
    CREATE DATABASE BarangKuDB;
END
GO

-- Matikan AUTO_CLOSE (default SQLEXPRESS = ON) agar database tidak macet / RECOVERY_PENDING
ALTER DATABASE BarangKuDB SET AUTO_CLOSE OFF;
GO

USE BarangKuDB;
GO

-- 1. Tabel users
IF OBJECT_ID(N'dbo.users', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.users (
        id_user         INT IDENTITY(1,1) PRIMARY KEY,
        nama_panggilan  NVARCHAR(50)  NOT NULL,
        email           NVARCHAR(100) NOT NULL CONSTRAINT UQ_users_email UNIQUE,
        password_hash   NVARCHAR(255) NOT NULL,
        foto_profil     NVARCHAR(255) NULL,
        token_sesi      NVARCHAR(64)  NULL,
        tanggal_dibuat  DATETIME2     NOT NULL CONSTRAINT DF_users_dibuat DEFAULT SYSDATETIME()
    );
END
GO

-- 2. Tabel daftar
IF OBJECT_ID(N'dbo.daftar', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.daftar (
        id_daftar         INT IDENTITY(1,1) PRIMARY KEY,
        judul             NVARCHAR(100) NOT NULL,
        keterangan        NVARCHAR(MAX) NULL,
        tanggal_berangkat DATE          NULL,
        tanggal_pulang    DATE          NULL,
        kode_bagikan      NVARCHAR(12)  NOT NULL CONSTRAINT UQ_daftar_kode UNIQUE,
        link_aktif        BIT           NOT NULL CONSTRAINT DF_daftar_aktif DEFAULT 1,
        diarsipkan        BIT           NOT NULL CONSTRAINT DF_daftar_arsip DEFAULT 0,
        foto_perjalanan   NVARCHAR(255) NULL,
        tanggal_dibuat    DATETIME2     NOT NULL CONSTRAINT DF_daftar_dibuat DEFAULT SYSDATETIME()
    );
END
GO

-- Tambah kolom diarsipkan & foto_perjalanan jika tabel daftar sudah ada sebelumnya
IF COL_LENGTH(N'dbo.daftar', N'diarsipkan') IS NULL
BEGIN
    ALTER TABLE dbo.daftar
    ADD diarsipkan BIT NOT NULL CONSTRAINT DF_daftar_arsip DEFAULT 0;
END
GO

IF COL_LENGTH(N'dbo.daftar', N'foto_perjalanan') IS NULL
BEGIN
    ALTER TABLE dbo.daftar
    ADD foto_perjalanan NVARCHAR(255) NULL;
END
GO

-- 3. Tabel anggota (pemilik & teman/tamu)
IF OBJECT_ID(N'dbo.anggota', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.anggota (
        id_anggota        INT IDENTITY(1,1) PRIMARY KEY,
        id_daftar         INT          NOT NULL,
        id_user           INT          NULL,
        nama_tampil       NVARCHAR(50) NOT NULL,
        peran             NVARCHAR(10) NOT NULL CONSTRAINT CK_anggota_peran CHECK (peran IN (N'pemilik', N'teman')),
        token_akses       NVARCHAR(64) NOT NULL CONSTRAINT UQ_anggota_token UNIQUE,
        tanggal_bergabung DATETIME2    NOT NULL CONSTRAINT DF_anggota_bergabung DEFAULT SYSDATETIME(),
        CONSTRAINT FK_anggota_daftar FOREIGN KEY (id_daftar)
            REFERENCES dbo.daftar(id_daftar) ON DELETE CASCADE,
        CONSTRAINT FK_anggota_users FOREIGN KEY (id_user)
            REFERENCES dbo.users(id_user) ON DELETE SET NULL
    );
END
GO

-- 4. Tabel barang
IF OBJECT_ID(N'dbo.barang', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.barang (
        id_barang       INT IDENTITY(1,1) PRIMARY KEY,
        id_daftar       INT           NOT NULL,
        nama_barang     NVARCHAR(100) NOT NULL,
        jumlah          INT           NOT NULL CONSTRAINT DF_barang_jumlah DEFAULT 1 CONSTRAINT CK_barang_jumlah CHECK (jumlah >= 1),
        kategori        NVARCHAR(30)  NOT NULL,
        keterangan      NVARCHAR(MAX) NULL,
        foto_barang     NVARCHAR(255) NULL,
        sudah_dikemas   BIT           NOT NULL CONSTRAINT DF_barang_dikemas DEFAULT 0,
        sudah_dikemas_pulang BIT      NOT NULL CONSTRAINT DF_barang_dikemas_pulang DEFAULT 0,
        tanggal_diubah  DATETIME2     NOT NULL CONSTRAINT DF_barang_diubah DEFAULT SYSDATETIME(),
        CONSTRAINT FK_barang_daftar FOREIGN KEY (id_daftar)
            REFERENCES dbo.daftar(id_daftar) ON DELETE CASCADE
    );
END
GO

IF COL_LENGTH(N'dbo.barang', N'sudah_dikemas_pulang') IS NULL
BEGIN
    ALTER TABLE dbo.barang
    ADD sudah_dikemas_pulang BIT NOT NULL CONSTRAINT DF_barang_dikemas_pulang DEFAULT 0;
END
GO

-- 5. Tabel pembawa (1-to-0..1 dengan barang)
IF OBJECT_ID(N'dbo.pembawa', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.pembawa (
        id_barang       INT          PRIMARY KEY,
        nama_pembawa    NVARCHAR(50) NOT NULL,
        token_pembawa   NVARCHAR(64) NOT NULL,
        tanggal_dipilih DATETIME2    NOT NULL CONSTRAINT DF_pembawa_dipilih DEFAULT SYSDATETIME(),
        CONSTRAINT FK_pembawa_barang FOREIGN KEY (id_barang)
            REFERENCES dbo.barang(id_barang) ON DELETE CASCADE
    );
END
GO

-- Index untuk performa query umum
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_users_token_sesi' AND object_id = OBJECT_ID(N'dbo.users'))
    CREATE INDEX IX_users_token_sesi ON dbo.users(token_sesi) WHERE token_sesi IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_anggota_id_daftar' AND object_id = OBJECT_ID(N'dbo.anggota'))
    CREATE INDEX IX_anggota_id_daftar ON dbo.anggota(id_daftar);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_anggota_id_user' AND object_id = OBJECT_ID(N'dbo.anggota'))
    CREATE INDEX IX_anggota_id_user ON dbo.anggota(id_user) WHERE id_user IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_barang_id_daftar' AND object_id = OBJECT_ID(N'dbo.barang'))
    CREATE INDEX IX_barang_id_daftar ON dbo.barang(id_daftar);
GO

-- 6. Tabel notifikasi
IF OBJECT_ID(N'dbo.notifikasi', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.notifikasi (
        id_notifikasi   INT IDENTITY(1,1) PRIMARY KEY,
        id_user         INT           NOT NULL,
        id_daftar       INT           NULL,
        judul           NVARCHAR(120) NOT NULL,
        pesan           NVARCHAR(300) NOT NULL,
        tipe            NVARCHAR(20)  NOT NULL CONSTRAINT DF_notif_tipe DEFAULT N'info',
        sudah_dibaca    BIT           NOT NULL CONSTRAINT DF_notif_dibaca DEFAULT 0,
        tanggal_dibuat  DATETIME2     NOT NULL CONSTRAINT DF_notif_dibuat DEFAULT SYSDATETIME(),
        CONSTRAINT FK_notifikasi_users FOREIGN KEY (id_user)
            REFERENCES dbo.users(id_user) ON DELETE CASCADE,
        CONSTRAINT FK_notifikasi_daftar FOREIGN KEY (id_daftar)
            REFERENCES dbo.daftar(id_daftar) ON DELETE SET NULL
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_notifikasi_id_user' AND object_id = OBJECT_ID(N'dbo.notifikasi'))
    CREATE INDEX IX_notifikasi_id_user ON dbo.notifikasi(id_user, sudah_dibaca);
GO

PRINT N'BarangKuDB schema ready.';
GO
