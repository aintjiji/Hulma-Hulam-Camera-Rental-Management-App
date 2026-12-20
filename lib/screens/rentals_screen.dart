import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class RentalsScreen extends StatefulWidget {
  const RentalsScreen({super.key});
  @override
  State<RentalsScreen> createState() => _RentalsScreenState();
}

class _RentalsScreenState extends State<RentalsScreen> {
  RentalStatus? _filter; // null = All
  String _q = '';
  bool _searching = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final list = store.rentals.where((r) {
      if (_filter != null && r.status != _filter) return false;
      final gear = store.gearById(r.gearId)?.name ?? '';
      return '${r.renterName} ${r.contact} $gear'.toLowerCase().contains(_q.toLowerCase());
    }).toList()
      ..sort((a, b) => b.start.compareTo(a.start));

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(hintText: 'Search renter or gear', isDense: true),
              )
            : const Text('Rental Records'),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _q = '';
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _chip('All', null),
                for (final s in RentalStatus.values) _chip(s.label, s),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const EmptyState('No rentals found')
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    itemCount: list.length,
                    itemBuilder: (_, i) => _RentalCard(rental: list[i]),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: PrimaryFab(
                icon: Icons.edit_note,
                label: 'New Booking',
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const RentalFormPage()))),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, RentalStatus? s) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _filter == s,
          selectedColor: Colors.white,
          backgroundColor: Colors.white.withOpacity(0.4),
          side: BorderSide.none,
          onSelected: (_) => setState(() => _filter = s),
        ),
      );
}

class _RentalCard extends StatelessWidget {
  final Rental rental;
  const _RentalCard({required this.rental});

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final r = rental;
    final gear = store.gearById(r.gearId);
    return GlassCard(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => RentalFormPage(rental: r))),
      onLongPress: () async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Delete record?'),
            content: Text('Remove ${r.renterName}\'s rental permanently?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
            ],
          ),
        );
        if (ok == true) store.deleteRental(r);
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.renterName,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(r.contact, style: const TextStyle(color: Colors.black54)),
                const SizedBox(height: 6),
                Text(gear?.name ?? 'Removed gear',
                    style: const TextStyle(fontWeight: FontWeight.w500)),
                Text('${dateFmt.format(r.start)} · ${dateFmt.format(r.end)}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 4),
                Text('Total Fee: ${peso.format(r.totalFee)}  ${r.paid ? '(Paid)' : '(Unpaid)'}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          StatusPill(r.status),
        ],
      ),
    );
  }
}

class RentalFormPage extends StatefulWidget {
  final Rental? rental;
  const RentalFormPage({super.key, this.rental});
  @override
  State<RentalFormPage> createState() => _RentalFormPageState();
}

class _RentalFormPageState extends State<RentalFormPage> {
  final _key = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.rental?.renterName);
  late final _contact = TextEditingController(text: widget.rental?.contact);
  late final _fee = TextEditingController(
      text: widget.rental?.totalFee.toStringAsFixed(0) ?? '');
  late final _notes = TextEditingController(text: widget.rental?.notes);
  String? _gearId;
  DateTimeRange? _range;
  bool _paid = false;
  RentalStatus _status = RentalStatus.reserved;

  @override
  void initState() {
    super.initState();
    final r = widget.rental;
    if (r != null) {
      _gearId = r.gearId;
      _range = DateTimeRange(start: r.start, end: r.end);
      _paid = r.paid;
      _status = r.status;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    _fee.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _autoFee() {
    final store = context.read<AppStore>();
    final g = _gearId == null ? null : store.gearById(_gearId!);
    if (g != null && _range != null) {
      final days = _range!.end.difference(_range!.start).inDays + 1;
      _fee.text = (g.dailyRate * days).toStringAsFixed(0);
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() {
        _range = picked;
        _autoFee();
      });
    }
  }

  void _save() {
    final store = context.read<AppStore>();
    if (!_key.currentState!.validate()) return;
    if (_range == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pick the rental dates')));
      return;
    }
    final blocksCalendar =
        _status == RentalStatus.reserved || _status == RentalStatus.ongoing;
    if (blocksCalendar) {
      final clash = store.conflictFor(_gearId!, _range!.start, _range!.end,
          excludeId: widget.rental?.id);
      if (clash != null) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Double booking'),
            content: Text(
                'This gear is already booked by ${clash.renterName} '
                '(${dateFmt.format(clash.start)} – ${dateFmt.format(clash.end)}).'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))
            ],
          ),
        );
        return;
      }
    }
    final fee = double.parse(_fee.text.trim());
    final r = widget.rental;
    if (r == null) {
      store.saveRental(
          store.newRental(
              renterName: _name.text.trim(),
              contact: _contact.text.trim(),
              gearId: _gearId!,
              start: _range!.start,
              end: _range!.end,
              totalFee: fee,
              paid: _paid,
              status: _status,
              notes: _notes.text.trim()),
          isNew: true);
    } else {
      r
        ..renterName = _name.text.trim()
        ..contact = _contact.text.trim()
        ..gearId = _gearId!
        ..start = AppStore.dayOnly(_range!.start)
        ..end = AppStore.dayOnly(_range!.end)
        ..totalFee = fee
        ..paid = _paid
        ..status = _status
        ..notes = _notes.text.trim();
      store.saveRental(r, isNew: false);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final gears = context.read<AppStore>().gears;
    return AppBackdrop(
      child: Scaffold(
        appBar: AppBar(title: Text(widget.rental == null ? 'New Booking' : 'Edit Booking')),
        body: Form(
          key: _key,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Renter name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _contact,
                decoration: const InputDecoration(labelText: 'Facebook name / contact number'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _gearId,
                decoration: const InputDecoration(labelText: 'Equipment'),
                items: [
                  for (final g in gears)
                    DropdownMenuItem(
                        value: g.id, child: Text('${g.name} (${peso.format(g.dailyRate)}/day)'))
                ],
                onChanged: (v) => setState(() {
                  _gearId = v;
                  _autoFee();
                }),
                validator: (v) => v == null ? 'Choose equipment' : null,
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickRange,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(
                      labelText: 'Rental dates', suffixIcon: Icon(Icons.date_range)),
                  child: Text(_range == null
                      ? 'Select start and end date'
                      : '${dateFmt.format(_range!.start)} – ${dateFmt.format(_range!.end)}'),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _fee,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Total rental fee (₱)',
                    helperText: 'Auto-computed from rate × days; editable'),
                validator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  return (n == null || n < 0) ? 'Enter a valid amount' : null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<RentalStatus>(
                value: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: [
                  for (final s in RentalStatus.values)
                    DropdownMenuItem(value: s, child: Text(s.label))
                ],
                onChanged: (v) => setState(() => _status = v!),
              ),
              SwitchListTile(
                value: _paid,
                activeColor: kCrimson,
                title: const Text('Paid'),
                contentPadding: EdgeInsets.zero,
                onChanged: (v) => setState(() => _paid = v),
              ),
              TextFormField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
              const SizedBox(height: 20),
              PrimaryFab(icon: Icons.check, label: 'Save Booking', onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
