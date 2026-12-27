import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';

class VendorScreen extends StatefulWidget {
  const VendorScreen({super.key});
  @override
  State<VendorScreen> createState() => _VendorState();
}

class _VendorState extends State<VendorScreen> {
  String vid = 'v1';

  Future<void> editMotor(AppState s, [J? m]) async {
    final name = await ask(context, 'Nama motor', init: m?['name'] ?? '');
    if (name == null || name.isEmpty || !mounted) return;
    final cat = await ask(context, 'Kategori (Matic/Maxi/Bebek/Sport/Trail)', init: m?['cat'] ?? 'Matic');
    if (cat == null || !mounted) return;
    final price = int.tryParse(await ask(context, 'Harga per hari', init: '${m?['price'] ?? 80000}', number: true) ?? '');
    if (price == null || !mounted) return;
    final dep = int.tryParse(await ask(context, 'Deposit', init: '${m?['deposit'] ?? 300000}', number: true) ?? '');
    if (dep == null || price <= 0 || dep < 0) return;
    final data = <String, dynamic>{'name': name, 'cat': cat, 'price': price, 'deposit': dep};
    if (m == null) {
      (s.db['motors'] as List).add(<String, dynamic>{'id': 'm${DateTime.now().millisecondsSinceEpoch}', 'vendor': vid, 'blocks': [], ...data});
    } else {
      m.addAll(data);
    }
    s.update();
  }

  Future<void> block(AppState s, J m) async {
    final r = await showDateRangePicker(context: context, firstDate: dateOf(s.today), lastDate: dateOf(s.today + 90));
    if (r == null || !mounted) return;
    final a = dayOf(r.start), b = dayOf(r.end);
    if (!s.free(m['id'], a, b)) return snack(context, 'Bentrok dengan pesanan/blokir lain');
    (m['blocks'] as List).add([a, b]);
    s.update();
  }

  Future<String?> inspect() {
    final checks = <String, bool>{for (final k in ['Depan', 'Belakang', 'Kiri', 'Kanan', 'STNK', 'Helm']) k: false};
    final odo = TextEditingController();
    var fuel = 100.0;
    return showDialog<String>(context: context, builder: (d) => StatefulBuilder(builder: (d, set) => AlertDialog(
      title: const Text('Inspeksi (centang = baik/ada)'),
      content: SizedBox(width: 320, child: ListView(shrinkWrap: true, children: [
        for (final k in checks.keys) CheckboxListTile(dense: true, title: Text(k), value: checks[k], onChanged: (v) => set(() => checks[k] = v!)),
        TextField(controller: odo, keyboardType: TextInputType.number, onChanged: (_) => set(() {}), decoration: const InputDecoration(labelText: 'Odometer (km)')),
        Text('Bensin ${fuel.round()}%'),
        Slider(value: fuel, max: 100, divisions: 4, onChanged: (v) => set(() => fuel = v)),
      ])),
      actions: [FilledButton(
        onPressed: odo.text.isEmpty ? null : () => Navigator.pop(d, '${checks.entries.map((e) => '${e.key} ${e.value ? 'OK' : 'TIDAK'}').join(', ')}, ${odo.text} km, bensin ${fuel.round()}%'),
        child: const Text('Simpan'),
      )],
    )));
  }

  List<Widget> actions(AppState s, J b) => [
    if (b.st == Status.waitingVendorConfirmation) ...[
      btn('Terima', () { s.move(b, Status.confirmed); s.update(); }),
      btn('Tolak', () => s.cancel(b, byCustomer: false)),
    ],
    if (b.st == Status.confirmed) btn('Inspeksi awal & serahkan', () async {
      if (s.today < b['start']) return snack(context, 'Belum tanggal mulai sewa');
      final r = await inspect();
      if (r == null) return;
      b['awal'] = r;
      s.move(b, Status.activeRental);
      s.update();
    }),
    if (b.st == Status.returnInspection && b['akhir'] == null) btn('Inspeksi akhir', () async {
      final r = await inspect();
      if (r != null) { b['akhir'] = r; s.update(); }
    }),
    if (b.st == Status.returnInspection && b['akhir'] != null) ...[
      btn('Selesaikan', () => s.settle(b)),
      btn('Klaim kerusakan', () async {
        final n = int.tryParse(await ask(context, 'Nominal klaim', number: true) ?? '');
        if (n != null && n > 0) s.dispute(b, 'Klaim kerusakan mitra', n);
      }),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final v = s.vendor(vid);
    return Column(children: [
      DropdownButton<String>(value: vid, items: [for (final x in s.vendors) DropdownMenuItem(value: x['id'] as String, child: Text(x['name']))], onChanged: (x) => setState(() => vid = x!)),
      Expanded(child: v['verified'] != true ? const Center(child: Text('Menunggu verifikasi Admin')) : tabs(['Armada', 'Pesanan', 'Saldo'], [
        list([
          btn('Tambah unit', () => editMotor(s)),
          for (final m in s.motors.where((m) => m['vendor'] == vid)) box(m['name'], '${m['cat']}, ${rp(m['price'])}/hari, deposit ${rp(m['deposit'])}\nBlokir servis: ${(m['blocks'] as List).map((r) => '${fmtDay(r[0])}-${fmtDay(r[1])}').join(', ')}', [
            btn('Edit', () => editMotor(s, m)),
            btn('Blokir servis', () => block(s, m)),
            btn('Buka blokir', () { (m['blocks'] as List).clear(); s.update(); }),
          ]),
        ]),
        list([for (final b in s.bookings.reversed.where((b) => b['vendor'] == vid && b.st != Status.pendingPayment)) order(s, b, actions(s, b))]),
        list([box('Saldo bersih ${rp(s.balance(vid))}', 'Sudah ditarik ${rp(v['paidOut'])}', [
          btn('Tarik dana (simulasi)', () {
            final amount = s.balance(vid);
            if (amount <= 0) return snack(context, 'Saldo kosong');
            v['paidOut'] += amount;
            s.update();
            snack(context, 'Payout ${rp(amount)} berhasil');
          }),
        ])]),
      ])),
    ]);
  }
}
