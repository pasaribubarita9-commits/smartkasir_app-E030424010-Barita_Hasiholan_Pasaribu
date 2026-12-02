// Mengimpor pustaka dasar Flutter, SQLite, dan path
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

// Mengimpor model data Produk, Karyawan, dan Pelanggan
import '../models/produk.dart';
import '../models/karyawan.dart';
import '../models/pelanggan.dart';
import '../models/transaksi.dart';
import '../models/cart_item.dart';

// Kelas Pengelola Basis Data Lokal SQLite (Pola Desain Singleton)
class DatabaseHelper {
  // Instansiasi tunggal statis (Singleton Pattern)
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  // Getter pembuka koneksi basis data aktif
  Future<Database> get database async {
    if (_database != null) {
      // Menjamin seeder produk awal masuk jika tabel produk masih kosong
      await _seedProdukAwal(_database!);
      return _database!;
    }
    _database = await _initDB('smartkasir.db');
    // Menjamin seeder produk awal masuk saat pertama kali inisialisasi
    await _seedProdukAwal(_database!);
    return _database!;
  }

  // Inisialisasi berkas basis data SQLite (Mendukung Android fisik & Web Chrome)
  Future<Database> _initDB(String filePath) async {
    if (kIsWeb) {
      // Driver khusus SQLite WebAssembly untuk Google Chrome
      databaseFactory = databaseFactoryFfiWeb;
      return await databaseFactory.openDatabase(
        filePath,
        options: OpenDatabaseOptions(
          version: 4, // Ditingkatkan ke Versi 3 untuk tabel pelanggan
          onCreate: _createDB,
          onUpgrade: _onUpgradeDB,
        ),
      );
    } else {
      // Driver bawaan SQLite native untuk Android dan iOS
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, filePath);
      return await openDatabase(
        path,
        version: 4, // Ditingkatkan ke Versi 3 untuk tabel pelanggan
        onCreate: _createDB,
        onUpgrade: _onUpgradeDB,
      );
    }
  }

  // Seeder Data Produk Awal: Memastikan 6 produk bawaan selalu tersedia dan data lama tidak hilang
  Future<void> _seedProdukAwal(Database db) async {
    try {
      final count =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM produk'),
          ) ??
          0;
      // Hanya masukkan produk jika tabel produk benar-benar masih kosong
      if (count == 0) {
        for (final produk in produkAwalSQLite) {
          await db.insert('produk', produk.toMap());
        }
      }
    } catch (_) {
      // Mengabaikan jika tabel produk belum terbentuk saat migrasi bertahap
    }
  }

  // DDL: Pembuatan Tabel Basis Data Saat Instalasi Pertama (Database Creation)
  Future _createDB(Database db, int version) async {
    // 1. Pembuatan Tabel Produk (Modul M11)
    await db.execute(''' 
      CREATE TABLE produk ( 
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        kode_produk TEXT UNIQUE, 
        nama_produk TEXT NOT NULL, 
        kategori TEXT NOT NULL, 
        harga_beli REAL NOT NULL, 
        harga_jual REAL NOT NULL, 
        stok INTEGER NOT NULL, 
        gambar_path TEXT, 
        diskon_persen INTEGER DEFAULT 0, 
        created_at TEXT 
      ) 
    ''');

    // 2. Pembuatan Tabel Karyawan (Modul M12)
    await db.execute(''' 
      CREATE TABLE karyawan ( 
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        nama_karyawan TEXT NOT NULL, 
        pin TEXT NOT NULL, 
        peran TEXT NOT NULL 
      ) 
    ''');

    // 3. Pembuatan Tabel Pelanggan & Koordinat GPS Maps (Modul M13)
    await db.execute(''' 
      CREATE TABLE pelanggan ( 
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        kode_pelanggan TEXT UNIQUE NOT NULL, 
        nama_pelanggan TEXT NOT NULL, 
        nomor_wa TEXT NOT NULL, 
        alamat TEXT NOT NULL, 
        latitude REAL, 
        longitude REAL, 
        created_at TEXT NOT NULL 
      ) 
    ''');
    // 4. Tabel Transaksi Induk
    await db.execute('''
      CREATE TABLE transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nomor_faktur TEXT UNIQUE NOT NULL,
        tanggal_transaksi TEXT NOT NULL,
        id_karyawan INTEGER NOT NULL,
        id_pelanggan INTEGER,
        total_item INTEGER NOT NULL,
        total_belanja REAL NOT NULL,
        nominal_bayar REAL NOT NULL,
        nominal_kembali REAL NOT NULL,
        metode_pembayaran TEXT NOT NULL,
        status_transaksi TEXT DEFAULT 'SELESAI'
      )
    ''');

    // 5. Tabel Detail Transaksi
    await db.execute('''
      CREATE TABLE detail_transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        id_transaksi INTEGER NOT NULL,
        id_produk INTEGER NOT NULL,
        nama_produk TEXT NOT NULL,
        harga_satuan REAL NOT NULL,
        jumlah_qty INTEGER NOT NULL,
        subtotal REAL NOT NULL,
        FOREIGN KEY (id_transaksi)
          REFERENCES transaksi (id) ON DELETE CASCADE
      )
    ''');

    // Seeding Data Awal: 6 Produk Bawaan SmartKasir dari produk.dart
    await _seedProdukAwal(db);

    // Seeding Data Awal: Karyawan Default
    await db.rawInsert(''' 
      INSERT INTO karyawan (nama_karyawan, pin, peran) 
      VALUES ('Ahmad Kasir', '1234', 'Kasir') 
    ''');
    await db.rawInsert(''' 
      INSERT INTO karyawan (nama_karyawan, pin, peran) 
      VALUES ('Siti Supervisor', '8888', 'Manajer') 
    ''');

    // Seeding Data Awal: Pelanggan Binaan Awal (Dengan Koordinat GPS Banjarmasin)
    await db.rawInsert(''' 
      INSERT INTO pelanggan (kode_pelanggan, nama_pelanggan, nomor_wa, alamat, latitude, longitude, 
created_at) 
      VALUES ('CUST-001', 'Warung Bu Siti', '081234567890', 'Jl. Hasan Basri No. 12, Banjarmasin', -3.298280, 
114.588820, '2026-11-01 09:00:00') 
    ''');
    await db.rawInsert(''' 
      INSERT INTO pelanggan (kode_pelanggan, nama_pelanggan, nomor_wa, alamat, latitude, longitude, 
created_at) 
      VALUES ('CUST-002', 'Budi Santoso', '085712345678', 'Jl. Kayu Tangi II No. 45, Banjarmasin', -3.295410, 
114.582150, '2026-11-02 10:30:00') 
    ''');
  }

  // DDL: Migrasi Skema Bertahap saat Versi Database Naik (Schema Migration)
  Future _onUpgradeDB(Database db, int oldVersion, int newVersion) async {
    // 1. Memastikan struktur tabel produk versi lama tetap ada dan utuh
    await db.execute(''' 
      CREATE TABLE IF NOT EXISTS produk ( 
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        kode_produk TEXT UNIQUE, 
        nama_produk TEXT NOT NULL, 
        kategori TEXT NOT NULL, 
        harga_beli REAL NOT NULL, 
        harga_jual REAL NOT NULL, 
        stok INTEGER NOT NULL, 
        gambar_path TEXT, 
        diskon_persen INTEGER DEFAULT 0, 
        created_at TEXT 
      ) 
    ''');

    // 2. Memastikan data produk tidak hilang, dan jika kosong terisi 6 produk awal
    await _seedProdukAwal(db);

    if (oldVersion < 2) {
      // Menambahkan tabel karyawan jika berpindah dari versi 1
      await db.execute(''' 
        CREATE TABLE IF NOT EXISTS karyawan ( 
          id INTEGER PRIMARY KEY AUTOINCREMENT, 
          nama_karyawan TEXT NOT NULL, 
          pin TEXT NOT NULL, 
          peran TEXT NOT NULL 
        ) 
      ''');
      final countKaryawan =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM karyawan'),
          ) ??
          0;
      if (countKaryawan == 0) {
        await db.rawInsert(''' 
          INSERT INTO karyawan (nama_karyawan, pin, peran) 
          VALUES ('Ahmad Kasir', '1234', 'Kasir') 
        ''');
        await db.rawInsert(''' 
          INSERT INTO karyawan (nama_karyawan, pin, peran) 
          VALUES ('Siti Supervisor', '8888', 'Manajer') 
        ''');
      }
    }

    if (oldVersion < 3) {
      // Menambahkan tabel pelanggan jika berpindah dari versi 2
      await db.execute(''' 
        CREATE TABLE IF NOT EXISTS pelanggan ( 
          id INTEGER PRIMARY KEY AUTOINCREMENT, 
          kode_pelanggan TEXT UNIQUE NOT NULL, 
          nama_pelanggan TEXT NOT NULL, 
          nomor_wa TEXT NOT NULL, 
          alamat TEXT NOT NULL, 
          latitude REAL, 
          longitude REAL, 
          created_at TEXT NOT NULL 
        ) 
      ''');
      final countPelanggan =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM pelanggan'),
          ) ??
          0;
      if (countPelanggan == 0) {
        await db.rawInsert(''' 
          INSERT INTO pelanggan (kode_pelanggan, nama_pelanggan, nomor_wa, alamat, latitude, longitude, 
created_at) 
          VALUES ('CUST-001', 'Warung Bu Siti', '081234567890', 'Jl. Hasan Basri No. 12, Banjarmasin', 
3.298280, 114.588820, '2026-11-01 09:00:00') 
        ''');
        await db.rawInsert(''' 
          INSERT INTO pelanggan (kode_pelanggan, nama_pelanggan, nomor_wa, alamat, latitude, longitude, 
created_at) 
          VALUES ('CUST-002', 'Budi Santoso', '085712345678', 'Jl. Kayu Tangi II No. 45, Banjarmasin', 
3.295410, 114.582150, '2026-11-02 10:30:00') 
        ''');
      }
    }
    if (oldVersion < 4) {
      // Membuat tabel transaksi induk
      await db.execute('''
        CREATE TABLE IF NOT EXISTS transaksi (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          nomor_faktur TEXT UNIQUE NOT NULL,
          tanggal_transaksi TEXT NOT NULL,
          id_karyawan INTEGER NOT NULL,
          id_pelanggan INTEGER,
          total_item INTEGER NOT NULL,
          total_belanja REAL NOT NULL,
          nominal_bayar REAL NOT NULL,
          nominal_kembali REAL NOT NULL,
          metode_pembayaran TEXT NOT NULL,
          status_transaksi TEXT DEFAULT 'SELESAI'
        )
      ''');

      // Membuat tabel detail transaksi
      await db.execute('''
        CREATE TABLE IF NOT EXISTS detail_transaksi (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          id_transaksi INTEGER NOT NULL,
          id_produk INTEGER NOT NULL,
          nama_produk TEXT NOT NULL,
          harga_satuan REAL NOT NULL,
          jumlah_qty INTEGER NOT NULL,
          subtotal REAL NOT NULL,
          FOREIGN KEY (id_transaksi)
            REFERENCES transaksi (id) ON DELETE CASCADE
        )
      ''');
    }
  }

  // ==========================================
  // METODE CRUD: TABEL PELANGGAN (MODUL M13)
  // ==========================================

  // 1. CREATE: Menyimpan data pelanggan baru
  Future<int> insertPelanggan(Pelanggan pelanggan) async {
    final db = await instance.database;
    return await db.insert('pelanggan', pelanggan.toMap());
  }

  // 2. READ: Mengambil seluruh daftar pelanggan diurutkan dari yang terbaru
  Future<List<Pelanggan>> getAllPelanggan() async {
    final db = await instance.database;
    final result = await db.query('pelanggan', orderBy: 'id DESC');
    return result.map((json) => Pelanggan.fromMap(json)).toList();
  }

  // 3. READ: Mencari pelanggan berdasarkan nama, nomor WA, atau kode member (SQL LIKE)
  Future<List<Pelanggan>> searchPelanggan(String keyword) async {
    final db = await instance.database;
    final result = await db.query(
      'pelanggan',
      where:
          'nama_pelanggan LIKE ? OR nomor_wa LIKE ? OR kode_pelanggan LIKE ?',
      whereArgs: ['%$keyword%', '%$keyword%', '%$keyword%'],
      orderBy: 'id DESC',
    );
    return result.map((json) => Pelanggan.fromMap(json)).toList();
  }

  // 4. UPDATE: Memperbarui data profil dan koordinat GPS pelanggan
  Future<int> updatePelanggan(Pelanggan pelanggan) async {
    final db = await instance.database;
    return await db.update(
      'pelanggan',
      pelanggan.toMap(),
      where: 'id = ?',
      whereArgs: [pelanggan.id],
    );
  }

  // 5. DELETE: Menghapus data pelanggan berdasarkan ID
  Future<int> deletePelanggan(int id) async {
    final db = await instance.database;
    return await db.delete('pelanggan', where: 'id = ?', whereArgs: [id]);
  }

  // 6. COUNT: Menghitung total jumlah pelanggan terdaftar untuk ringkasan Dashboard
  Future<int> countPelanggan() async {
    final db = await instance.database;
    final result = await db.rawQuery('SELECT COUNT(*) as total FROM pelanggan');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==========================================
  // METODE CRUD: TABEL KARYAWAN (MODUL M12)
  // ==========================================

  Future<int> insertKaryawan(Karyawan karyawan) async {
    final db = await instance.database;
    return await db.insert('karyawan', karyawan.toMap());
  }

  Future<List<Karyawan>> getAllKaryawan() async {
    final db = await instance.database;
    final result = await db.query('karyawan', orderBy: 'id ASC');
    return result.map((json) => Karyawan.fromMap(json)).toList();
  }

  Future<int> updateKaryawan(Karyawan karyawan) async {
    final db = await instance.database;
    return await db.update(
      'karyawan',
      karyawan.toMap(),
      where: 'id = ?',
      whereArgs: [karyawan.id],
    );
  }

  Future<int> deleteKaryawan(int id) async {
    final db = await instance.database;
    return await db.delete('karyawan', where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  // METODE CRUD: TABEL PRODUK (MODUL M11)
  // ==========================================

  Future<int> insertProduk(Produk produk) async {
    final db = await instance.database;
    return await db.insert('produk', produk.toMap());
  }

  Future<List<Produk>> getAllProduk() async {
    final db = await instance.database;
    final result = await db.query('produk', orderBy: 'id DESC');
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<List<Produk>> getProdukByKategori(String kategori) async {
    final db = await instance.database;
    if (kategori == 'Semua') return await getAllProduk();
    final result = await db.query(
      'produk',
      where: 'kategori = ?',
      whereArgs: [kategori],
      orderBy: 'id DESC',
    );
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<List<Produk>> searchProduk(String keyword) async {
    final db = await instance.database;
    final result = await db.query(
      'produk',
      where: 'nama_produk LIKE ?',
      whereArgs: ['%$keyword%'],
      orderBy: 'id DESC',
    );
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<int> updateProduk(Produk produk) async {
    final db = await instance.database;
    return await db.update(
      'produk',
      produk.toMap(),
      where: 'id = ?',
      whereArgs: [produk.id],
    );
  }

  Future<int> deleteProduk(int id) async {
    final db = await instance.database;
    return await db.delete('produk', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> countProduk() async {
    final db = await instance.database;
    final result = await db.rawQuery('SELECT COUNT(*) as total FROM produk');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==========================================
  // MENYIMPAN TRANSAKSI DAN MENGURANGI STOK
  // ==========================================

  Future<int> simpanTransaksi(
    Transaksi transaksi,
    List<CartItem> keranjang,
  ) async {
    final db = await instance.database;

    return await db.transaction<int>((txn) async {
      final idTransaksi = await txn.insert('transaksi', transaksi.toMap());

      for (final item in keranjang) {
        final stokDiperbarui = await txn.rawUpdate(
          '''
          UPDATE produk
          SET stok = stok - ?
          WHERE id = ? AND stok >= ?
          ''',
          [item.kuantiti, item.produk.id, item.kuantiti],
        );

        if (stokDiperbarui == 0) {
          throw Exception('Stok ${item.produk.nama} tidak mencukupi.');
        }

        await txn.insert(
          'detail_transaksi',
          DetailTransaksi(
            idTransaksi: idTransaksi,
            idProduk: item.produk.id!,
            namaProduk: item.produk.nama,
            hargaSatuan: item.produk.hargaJual,
            jumlahQty: item.kuantiti,
            subtotal: item.subtotal,
          ).toMap(),
        );
      }

      return idTransaksi;
    });
  } // Mengambil semua riwayat transaksi

  Future<List<Transaksi>> getAllTransaksi() async {
    final db = await instance.database;
    final result = await db.query('transaksi', orderBy: 'id DESC');

    return result.map((json) => Transaksi.fromMap(json)).toList();
  }

  // Mengambil detail barang dalam satu transaksi
  Future<List<DetailTransaksi>> getDetailTransaksi(int idTransaksi) async {
    final db = await instance.database;

    final result = await db.query(
      'detail_transaksi',
      where: 'id_transaksi = ?',
      whereArgs: [idTransaksi],
    );

    return result.map((json) => DetailTransaksi.fromMap(json)).toList();
  }

  // Menghitung total omzet transaksi hari ini
  Future<double> getRingkasanOmzetHariIni() async {
    final db = await instance.database;

    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(total_belanja), 0) AS total_omzet
      FROM transaksi
      WHERE date(tanggal_transaksi) = date('now', 'localtime')
      AND status_transaksi = 'SELESAI'
      ''');

    return (result.first['total_omzet'] as num).toDouble();
  }

  // Membuat nomor faktur transaksi otomatis
  Future<String> generateNomorFaktur() async {
    final db = await instance.database;

    final sekarang = DateTime.now();
    final tanggal =
        '${sekarang.year}'
        '${sekarang.month.toString().padLeft(2, '0')}'
        '${sekarang.day.toString().padLeft(2, '0')}';

    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) AS total
      FROM transaksi
      WHERE nomor_faktur LIKE ?
      ''',
      ['TRX-$tanggal-%'],
    );

    final jumlah = (result.first['total'] as num).toInt() + 1;

    return 'TRX-$tanggal-${jumlah.toString().padLeft(4, '0')}';
  }
}
