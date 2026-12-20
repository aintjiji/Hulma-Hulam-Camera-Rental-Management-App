import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focused = DateTime.now();
  DateTime _selected = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final bookings = store.bookingsOn(_selected);

    return Scaffold(
      appBar: AppBar(title: const Text('Availability Calendar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          GlassCard(
            padding: const EdgeInsets.all(8),
            child: TableCalendar<Rental>(
              firstDay: DateTime.utc(2020),
              lastDay: DateTime.utc(2035),
              focusedDay: _focused,
              selectedDayPredicate: (d) => isSameDay(d, _selected),
              eventLoader: store.bookingsOn,
              onDaySelected: (sel, foc) => setState(() {
                _selected = sel;
                _focused = foc;
              }),
              onPageChanged: (f) => _focused = f,
              headerStyle: const HeaderStyle(
                  formatButtonVisible: false, titleCentered: true),
              calendarStyle: CalendarStyle(
                selectedDecoration:
                    const BoxDecoration(color: kCrimson, shape: BoxShape.rectangle, borderRadius: BorderRadius.all(Radius.circular(8))),
                todayDecoration: BoxDecoration(
                    color: kCrimson.withOpacity(0.25),
                    shape: BoxShape.rectangle,
                    borderRadius: const BorderRadius.all(Radius.circular(8))),
                todayTextStyle: const TextStyle(color: kInk),
                markerDecoration:
                    const BoxDecoration(color: kCrimson, shape: BoxShape.circle),
                markersMaxCount: 3,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Bookings for ${dateFmt.format(_selected)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          if (bookings.isEmpty)
            const GlassCard(child: Text('No bookings — all gear is available.'))
          else
            for (final r in bookings)
              GlassCard(
                child: Row(children: [
                  GearThumb(gear: store.gearById(r.gearId), size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Renter: ${r.renterName}',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('Gear: ${store.gearById(r.gearId)?.name ?? 'Removed gear'}'),
                        Text('${dateFmt.format(r.start)} – ${dateFmt.format(r.end)}',
                            style: const TextStyle(fontSize: 12, color: Colors.black54)),
                      ],
                    ),
                  ),
                  StatusPill(r.status),
                ]),
              ),
          if (store.gears.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Gear on this date',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in store.gears)
                  Pill(
                    '${g.name} · ${store.isRentedOn(g, _selected) ? 'Rented' : 'Free'}',
                    store.isRentedOn(g, _selected) ? kCrimson : const Color(0xFF2E9E4F),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
