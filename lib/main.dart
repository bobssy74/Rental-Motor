import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'state.dart';
import 'screens/admin.dart';
import 'screens/customer.dart';
import 'screens/vendor.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(ChangeNotifierProvider(
    create: (_) => AppState(prefs),
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF00695C)), home: const Home()),
  ));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int role = 0;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text('Rental Motor ${fmtDay(s.today)}', style: const TextStyle(fontSize: 16)), actions: [
        IconButton(tooltip: 'Simulasi +1 hari', icon: const Icon(Icons.fast_forward), onPressed: () { s.db['offset'] += 1; s.update(); }),
        IconButton(tooltip: 'Reset data', icon: const Icon(Icons.restart_alt), onPressed: s.reset),
      ]),
      body: SafeArea(child: Column(children: [
        SegmentedButton<int>(
          segments: const [ButtonSegment(value: 0, label: Text('Penyewa')), ButtonSegment(value: 1, label: Text('Mitra')), ButtonSegment(value: 2, label: Text('Admin'))],
          selected: {role},
          onSelectionChanged: (v) => setState(() => role = v.first),
        ),
        Expanded(child: const [CustomerScreen(), VendorScreen(), AdminScreen()][role]),
      ])),
    );
  }
}
