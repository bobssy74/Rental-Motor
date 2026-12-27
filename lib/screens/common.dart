import 'package:flutter/material.dart';
import '../models.dart';
import '../state.dart';

void snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

Future<String?> ask(BuildContext c, String title, {String init = '', bool number = false}) {
  final t = TextEditingController(text: init);
  return showDialog<String>(context: c, builder: (d) => AlertDialog(
    title: Text(title),
    content: TextField(controller: t, autofocus: true, keyboardType: number ? TextInputType.number : TextInputType.text),
    actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Batal')), FilledButton(onPressed: () => Navigator.pop(d, t.text.trim()), child: const Text('Simpan'))],
  ));
}

Widget tabs(List<String> titles, List<Widget> views) => DefaultTabController(
  length: titles.length,
  child: Column(children: [TabBar(tabs: [for (final t in titles) Tab(text: t)]), Expanded(child: TabBarView(children: views))]),
);

Widget list(List<Widget> children) => ListView(padding: const EdgeInsets.all(12), children: children.isEmpty ? [const Text('Belum ada data.')] : children);

Widget box(String title, String body, [List<Widget> actions = const []]) => Card(child: Padding(
  padding: const EdgeInsets.all(12),
  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
    Text(body),
    Wrap(spacing: 8, children: actions),
  ]),
));

Widget btn(String t, VoidCallback f) => FilledButton.tonal(onPressed: f, child: Text(t));

Widget order(AppState s, J b, List<Widget> actions) {
  var info = '${b.label}\n${s.vendor(b['vendor'])['name']}\n${fmtDay(b['start'])} - ${fmtDay(b['end'])}\nSewa+add-on ${rp(b['rent'])}, deposit ${rp(b['deposit'])}';
  if (b.st == Status.overdue) info += '\nDenda berjalan ${rp(s.lateFee(b))}';
  if (b['reason'] != null) info += '\nSengketa: ${b['reason']} (klaim ${rp(b['claim'])})';
  if (b['refund'] != null) info += '\nRefund ${rp(b['refund'])}, denda ${rp(b['late'] ?? 0)}, potongan kerusakan ${rp(b['damage'] ?? 0)}';
  for (final k in ['awal', 'akhir']) {
    if (b[k] != null) info += '\nInspeksi $k: ${b[k]}';
  }
  if (b['review'] != null) info += '\nUlasan: ${b['review']}';
  return box('#${b['no']} ${s.names(b)}', info, actions);
}
