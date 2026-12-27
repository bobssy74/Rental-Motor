import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';

class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key});
  @override
  State<CustomerScreen> createState() => _CustomerState();
}

class _CustomerState extends State<CustomerScreen> {
  String city = 'Semua', cat = 'Semua', partner = 'Semua';
  final cart = <String>{};

  Widget drop(String label, String value, Iterable<String> items, ValueChanged<String> f) => Expanded(child: DropdownButtonFormField<String>(
    isExpanded: true, value: value, decoration: InputDecoration(labelText: label),
    items: [for (final i in {'Semua', ...items}) DropdownMenuItem(value: i, child: Text(i))],
    onChanged: (v) => setState(() => f(v!)),
  ));

  Future<void> checkout(AppState s) async {
    final now = dateOf(s.today);
    final r = await showDateRangePicker(context: context, firstDate: now, lastDate: dateOf(s.today + 90));
    if (r == null || !mounted) return;
    final start = dayOf(r.start), end = dayOf(r.end), days = end - start + 1;
    var helm = false, coat = false;
    final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, set) {
      final addon = (helm ? 10000 : 0) + (coat ? 5000 : 0);
      final rent = cart.fold<int>(0, (t, i) => t + (s.motor(i)['price'] as int));
      final dep = cart.fold<int>(0, (t, i) => t + (s.motor(i)['deposit'] as int));
      return AlertDialog(
        title: Text('Rincian $days hari'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          CheckboxListTile(title: const Text('Helm tambahan 10rb/hari'), value: helm, onChanged: (v) => set(() => helm = v!)),
          CheckboxListTile(title: const Text('Jas hujan 5rb/hari'), value: coat, onChanged: (v) => set(() => coat = v!)),
          Text('Sewa ${rp(rent * days)}\nAdd-on ${rp(addon * days)}\nDeposit ${rp(dep)}\nTotal ${rp((rent + addon) * days + dep)}\n\nBatal setelah dikonfirmasi: potong 10% sewa (H-2 atau lebih), 50% jika kurang. Telat: 150% tarif harian.'),
        ]),
        actions: [FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Buat pesanan'))],
      );
    }));
    if (ok != true || !mounted) return;
    final err = s.checkout(cart, start, end, (helm ? 10000 : 0) + (coat ? 5000 : 0));
    if (err == null) setState(cart.clear);
    snack(context, err ?? 'Pesanan dibuat. Bayar di tab Pesanan.');
  }

  List<Widget> actions(AppState s, J b) => [
    if (b.st == Status.pendingPayment) btn('Bayar ke Escrow', () => s.pay(b)),
    if (flow[b.st]?.contains(Status.cancelled) ?? false) btn('Batalkan (potongan ${rp(s.cancelFee(b))})', () => s.cancel(b)),
    if (b.st == Status.activeRental) btn('Perpanjang', () async {
      final d = await showDatePicker(context: context, initialDate: dateOf(b['end'] + 1), firstDate: dateOf(b['end'] + 1), lastDate: dateOf(b['end'] + 60));
      if (d == null || !mounted) return;
      snack(context, s.extend(b, dayOf(d)) ?? 'Diperpanjang, tambahan dibayar ke Escrow');
    }),
    if (b.st == Status.activeRental || b.st == Status.overdue) btn('Kembalikan motor', () => s.giveBack(b)),
    if (flow[b.st]?.contains(Status.disputed) ?? false) btn('Ajukan sengketa', () async {
      final t = await ask(context, 'Alasan sengketa');
      if (t != null && t.isNotEmpty) s.dispute(b, t);
    }),
    if (b.st == Status.completed && b['review'] == null) btn('Beri ulasan', () async {
      final t = await ask(context, 'Rating 1-5 dan komentar');
      if (t != null && t.isNotEmpty) { b['review'] = t; s.update(); }
    }),
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final shown = s.motors.where((m) {
      final v = s.vendor(m['vendor']);
      return v['verified'] == true && (city == 'Semua' || v['city'] == city) && (partner == 'Semua' || v['name'] == partner) && (cat == 'Semua' || m['cat'] == cat);
    });
    final u = s.user;
    return tabs(['Cari', 'Pesanan', 'Dokumen'], [
      Column(children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
          drop('Kota', city, s.vendors.map((v) => v['city'] as String), (v) => city = v),
          drop('Mitra', partner, s.vendors.map((v) => v['name'] as String), (v) => partner = v),
          drop('Kategori', cat, s.motors.map((m) => m['cat'] as String), (v) => cat = v),
        ])),
        Expanded(child: list([for (final m in shown) Card(child: CheckboxListTile(
          secondary: const Icon(Icons.two_wheeler, size: 36),
          title: Text(m['name']),
          subtitle: Text('${s.vendor(m['vendor'])['name']}, ${m['cat']}\n${rp(m['price'])}/hari, deposit ${rp(m['deposit'])}'),
          value: cart.contains(m['id']),
          onChanged: (v) {
            if (v! && cart.any((i) => s.motor(i)['vendor'] != m['vendor'])) return snack(context, '1 pesanan hanya boleh 1 mitra');
            setState(() => v ? cart.add(m['id']) : cart.remove(m['id']));
          },
        ))])),
        if (cart.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: FilledButton(onPressed: () => checkout(s), child: Text('Checkout ${cart.length} motor'))),
      ]),
      list([for (final b in s.bookings.reversed) order(s, b, actions(s, b))]),
      list([box(u['name'], 'Status e-KTP/SIM: ${u['doc']}\nNIK: ${u['nik']}', [
        if (u['doc'] != 'DISETUJUI') btn('Unggah e-KTP/SIM (simulasi)', () async {
          final n = await ask(context, 'NIK (dummy) untuk dokumen', number: true);
          if (n != null && n.isNotEmpty) { u['nik'] = n; s.setDoc('MENUNGGU'); }
        }),
      ])]),
    ]);
  }
}
