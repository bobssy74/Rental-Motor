import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class AppState extends ChangeNotifier {
  AppState(this.prefs) {
    final s = prefs.getString('db');
    db = s == null ? _seed() : jsonDecode(s) as J;
    update();
  }
  final SharedPreferences prefs;
  late J db;

  List<J> _list(String k) => (db[k] as List).cast<J>();
  List<J> get vendors => _list('vendors');
  List<J> get motors => _list('motors');
  List<J> get bookings => _list('bookings');
  J get user => db['user'] as J;
  List get blacklist => db['blacklist'] as List;
  int get today => dayOf(DateTime.now()) + (db['offset'] as int);
  J vendor(String id) => vendors.firstWhere((v) => v['id'] == id);
  J motor(String id) => motors.firstWhere((m) => m['id'] == id);
  String names(J b) => (b['motors'] as List).map((i) => motor(i as String)['name']).join(', ');

  J _seed() {
    J v(String id, String name, String city, bool ok) => {'id': id, 'name': name, 'city': city, 'verified': ok, 'paidOut': 0};
    J m(String id, String vid, String name, String cat, int price, int dep) =>
        {'id': id, 'vendor': vid, 'name': name, 'cat': cat, 'price': price, 'deposit': dep, 'blocks': []};
    return jsonDecode(jsonEncode({
      'vendors': [v('v1', 'Jogja Roda Rent', 'Yogyakarta', true), v('v2', 'Bali Ride', 'Denpasar', true), v('v3', 'Ambon Motor', 'Ambon', true), v('v4', 'Jaksel Sewa (baru)', 'Jakarta', false)],
      'motors': [
        m('m1', 'v1', 'Honda BeAT', 'Matic', 75000, 300000), m('m2', 'v1', 'Honda Vario 160', 'Matic', 110000, 400000),
        m('m3', 'v2', 'Yamaha NMAX', 'Maxi', 160000, 600000), m('m4', 'v2', 'Honda CRF150L', 'Trail', 200000, 800000),
        m('m5', 'v2', 'Honda Scoopy', 'Matic', 90000, 300000), m('m6', 'v3', 'Honda Supra X', 'Bebek', 65000, 250000),
        m('m7', 'v3', 'Yamaha Vixion', 'Sport', 130000, 500000), m('m8', 'v4', 'Honda PCX', 'Maxi', 170000, 600000),
      ],
      'bookings': [], 'blacklist': [], 'offset': 0,
      'user': {'name': 'Andi Pratama', 'nik': '', 'doc': 'BELUM_UNGGAH'},
    })) as J;
  }

  void update() {
    for (final b in bookings) {
      if (b.st == Status.activeRental && today > (b['end'] as int)) move(b, Status.overdue);
    }
    prefs.setString('db', jsonEncode(db));
    notifyListeners();
  }

  void reset() { db = _seed(); update(); }

  bool move(J b, Status to) {
    if (!(flow[b.st]?.contains(to) ?? false)) return false;
    b['status'] = to.name;
    return true;
  }

  bool free(String motorId, int start, int end, [J? except]) {
    for (final r in motor(motorId)['blocks'] as List) {
      if (start <= (r[1] as int) && end >= (r[0] as int)) return false;
    }
    return !bookings.any((b) {
      if (identical(b, except) || b.st == Status.completed || b.st == Status.cancelled || !(b['motors'] as List).contains(motorId)) return false;
      final last = b.st == Status.overdue ? max(today, b['end'] as int) : b['end'] as int;
      return start <= last && end >= (b['start'] as int);
    });
  }

  String? checkout(Set<String> ids, int start, int end, int addonPerDay) {
    if (ids.isEmpty) return 'Pilih motor dulu';
    if (ids.map((i) => motor(i)['vendor']).toSet().length != 1) return '1 pesanan hanya boleh 1 mitra';
    if (blacklist.contains(user['nik']) && user['nik'] != '') return 'Akun Anda masuk blacklist';
    if (start < today) return 'Tanggal sudah lewat';
    if (ids.any((i) => !free(i, start, end))) return 'Jadwal bentrok / motor diblokir';
    final daily = ids.fold<int>(0, (s, i) => s + (motor(i)['price'] as int)) + addonPerDay;
    (db['bookings'] as List).add(<String, dynamic>{
      'no': bookings.length + 1, 'vendor': motor(ids.first)['vendor'], 'motors': ids.toList(),
      'start': start, 'end': end, 'daily': daily, 'rent': daily * (end - start + 1),
      'deposit': ids.fold<int>(0, (s, i) => s + (motor(i)['deposit'] as int)),
      'status': Status.pendingPayment.name,
    });
    update();
    return null;
  }

  void pay(J b) {
    if (move(b, Status.paidHeld) && user['doc'] == 'DISETUJUI') move(b, Status.waitingVendorConfirmation);
    update();
  }

  void setDoc(String s) {
    user['doc'] = s;
    for (final b in bookings.where((b) => b.st == Status.paidHeld).toList()) {
      if (s == 'DISETUJUI') move(b, Status.waitingVendorConfirmation);
      if (s == 'DITOLAK') cancel(b, byCustomer: false);
    }
    update();
  }

  int cancelFee(J b) => b.st != Status.confirmed ? 0 : ((b['rent'] as int) * ((b['start'] as int) - today >= 2 ? 0.1 : 0.5)).round();

  void cancel(J b, {bool byCustomer = true}) {
    final fee = byCustomer ? cancelFee(b) : 0;
    final paid = b.st != Status.pendingPayment;
    if (!move(b, Status.cancelled)) return;
    b['commission'] = (fee * 0.1).round();
    b['net'] = fee - (b['commission'] as int);
    b['refund'] = paid ? b.total - fee : 0;
    update();
  }

  String? extend(J b, int newEnd) {
    if (b.st != Status.activeRental) return 'Hanya untuk sewa aktif';
    final end = b['end'] as int;
    if (newEnd <= end) return 'Pilih tanggal setelah jadwal kembali';
    if ((b['motors'] as List).any((i) => !free(i as String, end + 1, newEnd, b))) return 'Bentrok dengan jadwal lain';
    b['rent'] = (b['rent'] as int) + (newEnd - end) * (b['daily'] as int);
    b['end'] = newEnd;
    update();
    return null;
  }

  int lateFee(J b) => (max(0, (b['returned'] as int? ?? today) - (b['end'] as int)) * (b['daily'] as int) * 1.5).round();

  void giveBack(J b) {
    if (move(b, Status.returnInspection)) b['returned'] = today;
    update();
  }

  void dispute(J b, String reason, [int claim = 0]) {
    final late = lateFee(b);
    if (move(b, Status.disputed)) {
      b['reason'] = reason;
      b['claim'] = claim;
      b['returned'] ??= today;
      b['late'] = late;
    }
    update();
  }

  void settle(J b, [int damage = 0]) {
    final dep = b['deposit'] as int;
    final late = min(lateFee(b), dep);
    final cut = max(0, min(damage, dep - late));
    if (!move(b, Status.completed)) return;
    final gross = (b['rent'] as int) + late;
    b['late'] = late;
    b['damage'] = cut;
    b['commission'] = (gross * 0.1).round();
    b['net'] = gross - (b['commission'] as int) + cut;
    b['refund'] = dep - late - cut;
    update();
  }

  int sum(Iterable<J> l, String k) => l.fold(0, (s, b) => s + (b[k] as int? ?? 0));
  int balance(String vid) => sum(bookings.where((b) => b['vendor'] == vid), 'net') - (vendor(vid)['paidOut'] as int);
  int get escrow => bookings.where((b) => b.st.index >= Status.paidHeld.index && b.st != Status.completed && b.st != Status.cancelled).fold(0, (s, b) => s + b.total);
}
