import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../helpers/database_helper.dart';
import '../models/transaksi.dart';

class RiwayatTransaksiPage extends StatefulWidget {
  const RiwayatTransaksiPage({super.key});

  @override
  State<RiwayatTransaksiPage> createState() => _RiwayatTransaksiPageState();
}

class _RiwayatTransaksiPageState extends State<RiwayatTransaksiPage> {
  List<Transaksi> _daftarTransaksi = [];
  bool _isLoading = true;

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
    _muatTransaksi();
  }

  Future<void> _muatTransaksi() async {
    final data = await DatabaseHelper.instance.getAllTransaksi();

    if (!mounted) return;

    setState(() {
      _daftarTransaksi = data;
      _isLoading = false;
    });
  }

  Future<void> _lihatDetail(Transaksi transaksi) async {
    final detail = await DatabaseHelper.instance.getDetailTransaksi(
      transaksi.id!,
    );

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Faktur ${transaksi.nomorFaktur}'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tanggal: ${transaksi.tanggalTransaksi}'),
              const SizedBox(height: 12),
              const Text(
                'Daftar Barang:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: detail.length,
                  itemBuilder: (context, index) {
                    final item = detail[index];

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.namaProduk),
                      subtitle: Text(
                        '${item.jumlahQty} x ${_rupiah(item.hargaSatuan)}',
                      ),
                      trailing: Text(_rupiah(item.subtotal)),
                    );
                  },
                ),
              ),
              const Divider(),
              Text(
                'Total: ${_rupiah(transaksi.totalBelanja)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Text('Bayar: ${_rupiah(transaksi.nominalBayar)}'),
              Text('Kembali: ${_rupiah(transaksi.nominalKembali)}'),
              Text('Metode: ${transaksi.metodePembayaran}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _isLoading = true;
              });
              _muatTransaksi();
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _daftarTransaksi.isEmpty
          ? const Center(child: Text('Belum ada riwayat transaksi.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _daftarTransaksi.length,
              itemBuilder: (context, index) {
                final transaksi = _daftarTransaksi[index];

                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.teal,
                      child: Icon(Icons.receipt_long, color: Colors.white),
                    ),
                    title: Text(
                      transaksi.nomorFaktur,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${transaksi.tanggalTransaksi}\n'
                      '${transaksi.totalItem} item • '
                      '${transaksi.metodePembayaran}',
                    ),
                    isThreeLine: true,
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _rupiah(transaksi.totalBelanja),
                          style: const TextStyle(
                            color: Colors.teal,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Icon(Icons.chevron_right, size: 20),
                      ],
                    ),
                    onTap: () => _lihatDetail(transaksi),
                  ),
                );
              },
            ),
    );
  }
}
