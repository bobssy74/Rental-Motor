typedef J = Map<String, dynamic>;

enum Status { pendingPayment, paidHeld, waitingVendorConfirmation, confirmed, activeRental, overdue, returnInspection, completed, disputed, cancelled }

const flow = <Status, List<Status>>{
  Status.pendingPayment: [Status.paidHeld, Status.cancelled],
  Status.paidHeld: [Status.waitingVendorConfirmation, Status.cancelled],
  Status.waitingVendorConfirmation: [Status.confirmed, Status.cancelled],
  Status.confirmed: [Status.activeRental, Status.cancelled],
  Status.activeRental: [Status.overdue, Status.returnInspection, Status.disputed],
  Status.overdue: [Status.returnInspection, Status.disputed],
  Status.returnInspection: [Status.completed, Status.disputed],
  Status.disputed: [Status.completed],
};

extension BookingX on J {
  Status get st => Status.values.byName(this['status'] as String);
  String get label => st.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}').toUpperCase();
  int get total => (this['rent'] as int) + (this['deposit'] as int);
}

int dayOf(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
DateTime dateOf(int d) {
  final u = DateTime.fromMillisecondsSinceEpoch(d * 86400000, isUtc: true);
  return DateTime(u.year, u.month, u.day);
}
String fmtDay(int d) => '${dateOf(d).day}/${dateOf(d).month}/${dateOf(d).year}';
String rp(num n) => 'Rp${n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')}';
