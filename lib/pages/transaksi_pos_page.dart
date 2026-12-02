import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/database_helper.dart';
import '../models/cart_item.dart';
import '../models/produk.dart';
import '../models/transaksi.dart';

class TransaksiPosPage extends StatefulWidget {
  const TransaksiPosPage({super.key});

  @override
  State<TransaksiPosPage> createState() => _TransaksiPosPageState();
}

class _TransaksiPosPageState extends State<TransaksiPosPage> {
  List<Produk> _daftarProduk = [];
  final List<CartItem> _keranjang = [];

  final TextEditingController _cariController = TextEditingController();
  final TextEditingController _bayarController = TextEditingController();

  bool _isLoading = true;
  String _metodePembayaran = 'Tunai';

  double get _totalBelanja =>
      _keranjang.fold(0, (total, item) => total + item.subtotal);

  int get _totalItem =>
      _keranjang.fold(0, (total, item) => total + item.kuantiti);

  double get _nominalBayar => double.tryParse(_bayarController.text) ?? 0;

  double get _nominalKembali => _nominalBayar - _totalBelanja;

  String _rupiah(num angka) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(angka);
  }

  @override
  void initState() {
    super.initState();
    _muatProduk();
    _bayarController.addListener(_perbaruiTampilan);
  }

  @override
  void dispose() {
    _cariController.dispose();
    _bayarController.dispose();
    super.dispose();
  }

  void _perbaruiTampilan() {
    if (mounted) setState(() {});
  }

  Future<void> _muatProduk() async {
    final data = await DatabaseHelper.instance.getAllProduk();

    if (!mounted) return;

    setState(() {
      _daftarProduk = data;
      _isLoading = false;
    });
  }

  void _tambahKeKeranjang(Produk produk) {
    if (produk.stok <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Stok produk habis.')));
      return;
    }

    setState(() {
      final index = _keranjang.indexWhere(
        (item) => item.produk.id == produk.id,
      );

      if (index >= 0) {
        if (!_keranjang[index].tambahKuantiti()) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Jumlah melebihi stok.')),
          );
        }
      } else {
        _keranjang.add(CartItem(produk: produk));
      }
    });
  }

  void _ubahJumlah(CartItem item, int perubahan) {
    setState(() {
      if (perubahan > 0) {
        if (!item.tambahKuantiti()) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Jumlah melebihi stok.')),
          );
        }
      } else {
        item.kurangiKuantiti();
        if (item.kuantiti == 1) {
          // Jumlah minimal satu; gunakan tombol hapus untuk mengeluarkan barang.
        }
      }
    });
  }

  void _hapusItem(CartItem item) {
    setState(() {
      _keranjang.remove(item);
    });
  }

  Future<void> _simpanPembayaran() async {
    final prefs = await SharedPreferences.getInstance();
    final idKasirAktif = prefs.getInt('active_karyawan_id');
    if (idKasirAktif == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih kasir aktif terlebih dahulu.')),
      );
      return;
    }

    if (_keranjang.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Keranjang masih kosong.')));
      return;
    }

    if (_nominalBayar < _totalBelanja) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Uang pembayaran belum cukup.')),
      );
      return;
    }

    try {
      final nomorFaktur = await DatabaseHelper.instance.generateNomorFaktur();

      final transaksi = Transaksi(
        nomorFaktur: nomorFaktur,
        tanggalTransaksi: DateTime.now().toIso8601String(),
        idKaryawan: idKasirAktif,
        totalItem: _totalItem,
        totalBelanja: _totalBelanja,
        nominalBayar: _nominalBayar,
        nominalKembali: _nominalKembali,
        metodePembayaran: _metodePembayaran,
      );

      await DatabaseHelper.instance.simpanTransaksi(
        transaksi,
        List<CartItem>.from(_keranjang),
      );

      if (!mounted) return;

      setState(() {
        _keranjang.clear();
        _bayarController.clear();
      });

      await _muatProduk();

      if (!mounted) return;

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Transaksi Berhasil'),
          content: Text('Nomor faktur: $nomorFaktur'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menyimpan transaksi: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaksi Kasir POS'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _cariController,
                    decoration: const InputDecoration(
                      labelText: 'Cari produk',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Daftar Produk',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      ..._daftarProduk
                          .where(
                            (produk) => produk.nama.toLowerCase().contains(
                              _cariController.text.toLowerCase(),
                            ),
                          )
                          .map(
                            (produk) => ListTile(
                              title: Text(produk.nama),
                              subtitle: Text(
                                '${_rupiah(produk.hargaJual)} • Stok: ${produk.stok}',
                              ),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.add_shopping_cart,
                                  color: Colors.teal,
                                ),
                                onPressed: () => _tambahKeKeranjang(produk),
                              ),
                            ),
                          ),
                      const Divider(),
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Keranjang Belanja',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (_keranjang.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Belum ada produk dipilih.'),
                        ),
                      ..._keranjang.map(
                        (item) => ListTile(
                          title: Text(item.produk.nama),
                          subtitle: Text('${_rupiah(item.subtotal)}'),
                          leading: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () => _ubahJumlah(item, -1),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Text('${item.kuantiti}'),
                              IconButton(
                                onPressed: () => _ubahJumlah(item, 1),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                          trailing: IconButton(
                            onPressed: () => _hapusItem(item),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    border: const Border(top: BorderSide(color: Colors.grey)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total item: $_totalItem'),
                      const SizedBox(height: 4),
                      Text(
                        'Total belanja: ${_rupiah(_totalBelanja)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: _metodePembayaran,
                        decoration: const InputDecoration(
                          labelText: 'Metode pembayaran',
                          border: OutlineInputBorder(),
                        ),
                        items: ['Tunai', 'Transfer', 'QRIS']
                            .map(
                              (metode) => DropdownMenuItem(
                                value: metode,
                                child: Text(metode),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _metodePembayaran = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _bayarController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Nominal pembayaran',
                          prefixText: 'Rp ',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Kembalian: ${_rupiah(_nominalKembali < 0 ? 0 : _nominalKembali)}',
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _simpanPembayaran,
                          icon: const Icon(Icons.payment),
                          label: const Text('SIMPAN TRANSAKSI'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.all(16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
