import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'models.dart';
import 'theme.dart' show peso, dateFmt;

enum ReportPeriod { daily, weekly, monthly }

/// App data. With a [uid] it syncs with Cloud Firestore under
/// `users/{uid}/gears` and `users/{uid}/rentals` (Firestore keeps a local
/// cache, so records stay readable offline). Without a uid it is purely
/// in-memory, optionally filled with sample data (used by tests).
class AppStore extends ChangeNotifier {
  final String? uid;
  final FirebaseFirestore? _db;
  final List<Gear> gears = [];
  final List<Rental> rentals = [];
  int _seq = 100;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _gearSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _rentalSub;

  /// Last Firestore error (e.g. permission-denied), if any.
  String? syncError;
   
  /// Who is making changes (written into every activity log entry).
  final String actorName;
  final String actorEmail;

  /// Last saved state of each record, used to describe what changed.
  final Map<String, Map<String, dynamic>> _gearSnap = {};
  final Map<String, Map<String, dynamic>> _rentalSnap = {};

  AppStore({this.uid, this.actorName = '', this.actorEmail = '', bool seed = true})
      : _db = uid == null ? null : FirebaseFirestore.instance {
    if (_db != null) {
      _listen();
    } else if (seed) {
      _seed();
    }
  }

  CollectionReference<Map<String, dynamic>> get _gearCol =>
      _db!.collection('users').doc(uid).collection('gears');
  CollectionReference<Map<String, dynamic>> get _rentalCol =>
      _db!.collection('users').doc(uid).collection('rentals');

  void _listen() {
    _gearSub = _gearCol.snapshots().listen((snap) {
      gears
        ..clear()
        ..addAll(snap.docs.map((d) => Gear.fromMap(d.id, d.data())))
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _gearSnap
        ..clear()
        ..addEntries(gears.map((g) => MapEntry(g.id, g.toMap())));
      syncError = null;
      notifyListeners();
    }, onError: _onError);
    _rentalSub = _rentalCol.snapshots().listen((snap) {
      rentals
        ..clear()
        ..addAll(snap.docs.map((d) => Rental.fromMap(d.id, d.data())))
        ..sort((a, b) => b.start.compareTo(a.start));
      _rentalSnap
        ..clear()
        ..addEntries(rentals.map((r) => MapEntry(r.id, r.toMap())));
      syncError = null;
      notifyListeners();
    }, onError: _onError);
  }

  void _onError(Object e) {
    syncError = e.toString();
    debugPrint('Firestore error: $e');
    notifyListeners();
  }

  @override
  void dispose() {
    _gearSub?.cancel();
    _rentalSub?.cancel();
    super.dispose();
  }

  String _id() => '${_seq++}';

  static DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Gear? gearById(String id) {
    for (final g in gears) {
      if (g.id == id) return g;
    }
    return null;
  }

  // ---------- Gear ----------
  void saveGear(Gear g, {required bool isNew}) {
    if (isNew) gears.add(g);
    notifyListeners();
    if (_db == null) return;
    final now = g.toMap();
    if (isNew) {
      _log('added', 'Gear', g.name,
          '${peso.format(g.dailyRate)}/day · ${g.category} · ${g.condition}');
    } else {
      final changes = _gearChanges(_gearSnap[g.id], now);
      if (changes.isNotEmpty) _log('changed', 'Gear', g.name, changes.join('\n'));
    }
    _gearSnap[g.id] = now;
    _gearCol.doc(g.id).set(now).catchError(_onError);
  }

  /// Returns false when the gear still has active bookings.
  bool deleteGear(Gear g) {
    final inUse = rentals.any((r) =>
        r.gearId == g.id &&
        (r.status == RentalStatus.reserved || r.status == RentalStatus.ongoing));
    if (inUse) return false;
    gears.remove(g);
    notifyListeners();
    if (_db != null) {
      _log('removed', 'Gear', g.name, '${peso.format(g.dailyRate)}/day · ${g.category}');
      _gearSnap.remove(g.id);
      _gearCol.doc(g.id).delete().catchError(_onError);
    }
    return true;
  }

  Gear newGear({
    required String name,
    required String category,
    required double rate,
    required String condition,
    String? photoUrl,
  }) =>
      Gear(
          id: _db != null ? _gearCol.doc().id : _id(),
          name: name,
          category: category,
          dailyRate: rate,
          condition: condition,
          photoUrl: photoUrl);

  bool isRentedOn(Gear g, DateTime day) => rentals.any((r) =>
      r.gearId == g.id && _active(r) && r.coversDay(day));

  bool _active(Rental r) =>
      r.status == RentalStatus.reserved || r.status == RentalStatus.ongoing;

  // ---------- Rentals ----------
  /// The booking that clashes with [start]-[end] for [gearId], if any.
  Rental? conflictFor(String gearId, DateTime start, DateTime end, {String? excludeId}) {
    final s = dayOnly(start), e = dayOnly(end);
    for (final r in rentals) {
      if (r.id == excludeId || r.gearId != gearId || !_active(r)) continue;
      if (!s.isAfter(r.end) && !e.isBefore(r.start)) return r;
    }
    return null;
  }

  Rental newRental({
    required String renterName,
    required String contact,
    required String gearId,
    required DateTime start,
    required DateTime end,
    required double totalFee,
    required bool paid,
    required RentalStatus status,
    required String notes,
  }) =>
      Rental(
        id: _db != null ? _rentalCol.doc().id : _id(),
        renterName: renterName,
        contact: contact,
        gearId: gearId,
        start: dayOnly(start),
        end: dayOnly(end),
        totalFee: totalFee,
        paid: paid,
        status: status,
        notes: notes,
      );

  void saveRental(Rental r, {required bool isNew}) {
    if (isNew) rentals.insert(0, r);
    notifyListeners();
    if (_db == null) return;
    final now = r.toMap();
    final title = '${r.renterName} — ${gearById(r.gearId)?.name ?? 'Removed gear'}';
    if (isNew) {
      _log(
          'added',
          'Rental',
          title,
          '${dateFmt.format(r.start)} – ${dateFmt.format(r.end)} · '
              '${peso.format(r.totalFee)} · ${r.paid ? 'Paid' : 'Unpaid'} · ${r.status.label}');
    } else {
      final changes = _rentalChanges(_rentalSnap[r.id], now);
      if (changes.isNotEmpty) _log('changed', 'Rental', title, changes.join('\n'));
    }
    _rentalSnap[r.id] = now;
    _rentalCol.doc(r.id).set(now).catchError(_onError);
  }

  void deleteRental(Rental r) {
    rentals.remove(r);
    notifyListeners();
    if (_db != null) {
      _log('removed', 'Rental', '${r.renterName} — ${gearById(r.gearId)?.name ?? 'Removed gear'}',
          '${dateFmt.format(r.start)} – ${dateFmt.format(r.end)} · ${peso.format(r.totalFee)}');
      _rentalSnap.remove(r.id);
      _rentalCol.doc(r.id).delete().catchError(_onError);
    }
  }

  // ---------- Activity log ----------
  /// Appends an immutable entry to the shared top-level `logs` collection.
  void _log(String action, String entity, String title, String details) {
    _db!.collection('logs').add({
      'action': action, // added | changed | removed
      'entity': entity, // Gear | Rental
      'title': title,
      'details': details,
      'uid': uid,
      'userName': actorName,
      'userEmail': actorEmail,
      'createdAt': FieldValue.serverTimestamp(),
      'clientTime': DateTime.now().millisecondsSinceEpoch,
    }).catchError(_onError);
  }

  List<String> _gearChanges(Map<String, dynamic>? o, Map<String, dynamic> n) {
    if (o == null) return ['Details updated'];
    final out = <String>[];
    void f(String label, String key, [String Function(dynamic)? fmt]) {
      if (o[key] == n[key]) return;
      String show(dynamic v) => fmt != null ? fmt(v) : '${v ?? '—'}';
      out.add('$label: ${show(o[key])} → ${show(n[key])}');
    }

    f('Name', 'name');
    f('Category', 'category');
    f('Daily rate', 'dailyRate', (v) => peso.format((v ?? 0) as num));
    f('Condition', 'condition');
    if (o['photoUrl'] != n['photoUrl']) out.add('Photo updated');
    return out;
  }

  List<String> _rentalChanges(Map<String, dynamic>? o, Map<String, dynamic> n) {
    if (o == null) return ['Details updated'];
    final out = <String>[];
    String date(dynamic ms) =>
        dateFmt.format(DateTime.fromMillisecondsSinceEpoch((ms ?? 0) as int));
    void f(String label, String key, [String Function(dynamic)? fmt]) {
      if (o[key] == n[key]) return;
      String show(dynamic v) => fmt != null ? fmt(v) : '${v ?? '—'}';
      out.add('$label: ${show(o[key])} → ${show(n[key])}');
    }

    f('Renter', 'renterName');
    f('Contact', 'contact');
    f('Gear', 'gearId', (v) => gearById('$v')?.name ?? 'Removed gear');
    f('Start date', 'start', date);
    f('End date', 'end', date);
    f('Total fee', 'totalFee', (v) => peso.format((v ?? 0) as num));
    f('Payment', 'paid', (v) => v == true ? 'Paid' : 'Unpaid');
    f('Status', 'status', (v) => RentalStatus.values
        .firstWhere((s) => s.name == v, orElse: () => RentalStatus.reserved)
        .label);
    if (o['notes'] != n['notes']) out.add('Notes updated');
    return out;
  }

  void touch() => notifyListeners();

  List<Rental> bookingsOn(DateTime day) =>
      rentals.where((r) => _active(r) && r.coversDay(day)).toList();

  // ---------- Reports ----------
  (DateTime, DateTime) periodRange(ReportPeriod p, [DateTime? now]) {
    final d = dayOnly(now ?? DateTime.now());
    switch (p) {
      case ReportPeriod.daily:
        return (d, d);
      case ReportPeriod.weekly:
        final start = d.subtract(Duration(days: d.weekday - 1));
        return (start, start.add(const Duration(days: 6)));
      case ReportPeriod.monthly:
        return (DateTime(d.year, d.month, 1), DateTime(d.year, d.month + 1, 0));
    }
  }

  /// Rentals are counted in the period their start date falls in
  /// (cancelled ones are excluded).
  ReportData report(ReportPeriod p) {
    final (from, to) = periodRange(p);
    return reportRange(from, to);
  }

  /// Report for any start/end date (both days included), e.g. Jan 1 – Jan 21.
  ReportData reportRange(DateTime start, DateTime end) {
    final from = dayOnly(start), to = dayOnly(end);
    final inRange = rentals.where((r) =>
        r.status != RentalStatus.cancelled &&
        !r.start.isBefore(from) &&
        !r.start.isAfter(to));
    double income = 0, paid = 0;
    final byGear = <String, double>{};
    for (final r in inRange) {
      income += r.totalFee;
      if (r.paid) paid += r.totalFee;
      final name = gearById(r.gearId)?.name ?? 'Removed gear';
      byGear[name] = (byGear[name] ?? 0) + r.totalFee;
    }
    return ReportData(
      rentals: inRange.length,
      income: income,
      paid: paid,
      unpaid: income - paid,
      incomeByGear: byGear,
    );
  }

  void _seed() {
    final a7 = newGear(name: 'Sony A7III', category: 'Full-frame Mirrorless', rate: 2500, condition: 'Excellent');
    final r5 = newGear(name: 'Canon EOS R5', category: 'Full-frame Mirrorless', rate: 3200, condition: 'Excellent');
    final gh5 = newGear(name: 'Panasonic GH5', category: 'Mirrorless', rate: 1800, condition: 'Good');
    final lens = newGear(name: 'Sigma 24-70mm f/2.8', category: 'Lens', rate: 900, condition: 'Good');
    gears.addAll([a7, r5, gh5, lens]);

    final now = dayOnly(DateTime.now());
    DateTime d(int off) => now.add(Duration(days: off));
    rentals.addAll([
      newRental(renterName: 'John D.', contact: 'fb.com/johnd', gearId: a7.id, start: d(-1), end: d(2), totalFee: 10000, paid: true, status: RentalStatus.ongoing, notes: ''),
      newRental(renterName: 'Maria S.', contact: '0917 123 4567', gearId: r5.id, start: d(3), end: d(5), totalFee: 9600, paid: false, status: RentalStatus.reserved, notes: 'Pickup 9AM'),
      newRental(renterName: 'Ken R.', contact: 'fb.com/kenr', gearId: gh5.id, start: d(-12), end: d(-10), totalFee: 5400, paid: true, status: RentalStatus.returned, notes: ''),
      newRental(renterName: 'Liza M.', contact: 'fb.com/lizam', gearId: lens.id, start: d(-3), end: d(-2), totalFee: 1800, paid: false, status: RentalStatus.returned, notes: 'Unpaid balance'),
    ]);
  }
}
