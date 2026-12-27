import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final u = s.user;
    return tabs(['Verifikasi', 'Escrow', 'Sengketa', 'Blacklist'], [
      list([
        box('Dokumen ${u['name']}', 'NIK ${u['nik']}\nStatus ${u['doc']}', [
          if (u['doc'] == 'MENUNGGU') ...[
            btn('Setujui', () => s.setDoc('DISETUJUI')),
            btn('Revisi', () => s.setDoc('REVISI')),
            btn('Tolak', () => s.setDoc('DITOLAK')),
          ],
        ]),
        for (final v in s.vendors.where((v) => v['verified'] != true)) box(v['name'], '${v['city']}, menunggu verifikasi', [
          btn('Verifikasi mitra', () { v['verified'] = true; s.update(); }),
        ]),
      ]),
      list([
        box('Dana Escrow ${rp(s.escrow)}', 'Komisi platform (10%) ${rp(s.sum(s.bookings, 'commission'))}'),
        for (final b in s.bookings.reversed) order(s, b, const []),
      ]),
      list([for (final b in s.bookings.where((b) => b.st == Status.disputed)) order(s, b, [
        btn('Refund deposit ke penyewa', () => s.settle(b)),
        btn('Potong deposit untuk mitra', () async {
          final n = int.tryParse(await ask(context, 'Nominal potongan', init: '${b['claim']}', number: true) ?? '');
          if (n != null && n > 0) s.settle(b, n);
        }),
      ])]),
      list([
        btn('Tambah NIK ke blacklist', () async {
          final n = await ask(context, 'NIK', init: u['nik'], number: true);
          if (n != null && n.isNotEmpty && !s.blacklist.contains(n)) { s.blacklist.add(n); s.update(); }
        }),
        for (final n in s.blacklist) box('$n', 'Diblokir di semua mitra', [btn('Hapus', () { s.blacklist.remove(n); s.update(); })]),
      ]),
    ]);
  }
}
