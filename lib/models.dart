enum RentalStatus { reserved, ongoing, returned, cancelled }

extension RentalStatusLabel on RentalStatus {
  String get label => switch (this) {
        RentalStatus.reserved => 'Reserved',
        RentalStatus.ongoing => 'Ongoing',
        RentalStatus.returned => 'Returned',
        RentalStatus.cancelled => 'Cancelled',
      };
}

class Gear {
  final String id;
  String name;
  String category;
  double dailyRate;
  String condition;
  String? photoUrl; // Cloudinary URL once connected

  Gear({
    required this.id,
    required this.name,
    required this.category,
    required this.dailyRate,
    this.condition = 'Good',
    this.photoUrl,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'category': category,
        'dailyRate': dailyRate,
        'condition': condition,
        'photoUrl': photoUrl,
      };

  factory Gear.fromMap(String id, Map<String, dynamic> m) => Gear(
        id: id,
        name: (m['name'] ?? '') as String,
        category: (m['category'] ?? '') as String,
        dailyRate: ((m['dailyRate'] ?? 0) as num).toDouble(),
        condition: (m['condition'] ?? 'Good') as String,
        photoUrl: m['photoUrl'] as String?,
      );
}

class Rental {
  final String id;
  String renterName;
  String contact; // Facebook name or phone number
  String gearId;
  DateTime start;
  DateTime end;
  double totalFee;
  bool paid;
  RentalStatus status;
  String notes;

  Rental({
    required this.id,
    required this.renterName,
    required this.contact,
    required this.gearId,
    required this.start,
    required this.end,
    required this.totalFee,
    this.paid = false,
    this.status = RentalStatus.reserved,
    this.notes = '',
  });

  Map<String, dynamic> toMap() => {
        'renterName': renterName,
        'contact': contact,
        'gearId': gearId,
        'start': start.millisecondsSinceEpoch,
        'end': end.millisecondsSinceEpoch,
        'totalFee': totalFee,
        'paid': paid,
        'status': status.name,
        'notes': notes,
      };

  factory Rental.fromMap(String id, Map<String, dynamic> m) {
    DateTime day(dynamic ms) {
      final d = DateTime.fromMillisecondsSinceEpoch((ms ?? 0) as int);
      return DateTime(d.year, d.month, d.day);
    }

    return Rental(
      id: id,
      renterName: (m['renterName'] ?? '') as String,
      contact: (m['contact'] ?? '') as String,
      gearId: (m['gearId'] ?? '') as String,
      start: day(m['start']),
      end: day(m['end']),
      totalFee: ((m['totalFee'] ?? 0) as num).toDouble(),
      paid: (m['paid'] ?? false) as bool,
      status: RentalStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => RentalStatus.reserved,
      ),
      notes: (m['notes'] ?? '') as String,
    );
  }

  bool coversDay(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }
}

class ReportData {
  final int rentals;
  final double income;
  final double paid;
  final double unpaid;
  final Map<String, double> incomeByGear;

  ReportData({
    required this.rentals,
    required this.income,
    required this.paid,
    required this.unpaid,
    required this.incomeByGear,
  });
}
