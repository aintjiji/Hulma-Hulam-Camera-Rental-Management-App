import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../auth_store.dart';
import '../cloudinary_service.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'logs_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final today = DateTime.now();
    final items = store.gears
        .where((g) => '${g.name} ${g.category}'.toLowerCase().contains(_q.toLowerCase()))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (v) {
              if (v == 'logs') {
                Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const LogsScreen()));
              } else if (v == 'logout') {
                context.read<AuthStore>().logout();
              }
            },
            itemBuilder: (_) {
              final u = context.read<AuthStore>().user;
              return [
                PopupMenuItem(
                    enabled: false,
                    child: Text('${u?.name ?? ''}\n${u?.email ?? ''}')),
                const PopupMenuItem(
                    value: 'logs',
                    child: Row(children: [
                      Icon(Icons.history, size: 20),
                      SizedBox(width: 10),
                      Text('Activity logs'),
                    ])),
                const PopupMenuItem(value: 'logout', child: Text('Log out')),
              ];
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                hintText: 'Search gear...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const EmptyState('No gear found')
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final g = items[i];
                      final rented = store.isRentedOn(g, today);
                      return Dismissible(
                        key: ValueKey(g.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                              color: kCrimson, borderRadius: BorderRadius.circular(18)),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        confirmDismiss: (_) async {
                          final ok = store.deleteGear(g);
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                content: Text('Gear has active bookings and cannot be deleted')));
                          }
                          return false; // list rebuilds from the store
                        },
                        child: GlassCard(
                          onTap: () => showGearForm(context, gear: g),
                          child: Row(
                            children: [
                              GearThumb(gear: g, size: 64),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(g.name,
                                        style: const TextStyle(
                                            fontSize: 16, fontWeight: FontWeight.w600)),
                                    Text(g.category,
                                        style: const TextStyle(color: Colors.black54, fontSize: 13)),
                                    const SizedBox(height: 4),
                                    Text('${peso.format(g.dailyRate)}/day',
                                        style: const TextStyle(fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                              Pill(rented ? 'Rented' : 'Available',
                                  rented ? kCrimson : const Color(0xFF2E9E4F)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: PrimaryFab(
                icon: Icons.add, label: 'Add Gear', onPressed: () => showGearForm(context)),
          ),
        ],
      ),
    );
  }
}

Future<void> showGearForm(BuildContext context, {Gear? gear}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: kCreamLight,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _GearForm(gear: gear),
    ),
  );
}

class _GearForm extends StatefulWidget {
  final Gear? gear;
  const _GearForm({this.gear});
  @override
  State<_GearForm> createState() => _GearFormState();
}

class _GearFormState extends State<_GearForm> {
  final _key = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.gear?.name);
  late final _category = TextEditingController(text: widget.gear?.category);
  late final _rate = TextEditingController(
      text: widget.gear == null ? '' : widget.gear!.dailyRate.toStringAsFixed(0));
  late String _condition = widget.gear?.condition ?? 'Good';
  late String? _photoUrl = widget.gear?.photoUrl; // existing Cloudinary URL

  Uint8List? _bytes; // newly picked photo, uploaded on Save
  String _fileName = 'gear.jpg';
  bool _saving = false;
  String? _error;

  static const _conditions = ['Excellent', 'Good', 'Fair', 'Needs repair'];

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final x = await ImagePicker()
          .pickImage(source: source, maxWidth: 1600, imageQuality: 80);
      if (x == null) return;
      final b = await x.readAsBytes();
      setState(() {
        _bytes = b;
        _fileName = x.name;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = 'Could not open the photo: $e');
    }
  }

  void _choosePhoto() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.photo_camera),
            title: const Text('Take a photo'),
            onTap: () {
              Navigator.pop(ctx);
              _pick(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Choose from gallery'),
            onTap: () {
              Navigator.pop(ctx);
              _pick(ImageSource.gallery);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving || !_key.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    // 1) Photo -> Cloudinary (only when a new one was picked).
    var url = _photoUrl;
    if (_bytes != null) {
      try {
        url = await CloudinaryService.uploadImage(_bytes!, filename: _fileName);
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _error = 'Photo upload failed: $e';
        });
        return;
      }
    }
    if (!mounted) return;

    // 2) Gear details + photo URL -> Firestore (through AppStore).
    final store = context.read<AppStore>();
    final rate = double.parse(_rate.text.trim());
    final g = widget.gear;
    if (g == null) {
      store.saveGear(
          store.newGear(
              name: _name.text.trim(),
              category: _category.text.trim(),
              rate: rate,
              condition: _condition,
              photoUrl: url),
          isNew: true);
    } else {
      g
        ..name = _name.text.trim()
        ..category = _category.text.trim()
        ..dailyRate = rate
        ..condition = _condition
        ..photoUrl = url;
      store.saveGear(g, isNew: false);
    }
    Navigator.pop(context);
  }

  Widget _photoPreview() {
    Widget child;
    if (_bytes != null) {
      child = Image.memory(_bytes!, fit: BoxFit.cover);
    } else if (_photoUrl != null && _photoUrl!.isNotEmpty) {
      child = Image.network(_photoUrl!,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white70));
    } else {
      child = const Icon(Icons.add_a_photo, color: Colors.white70, size: 36);
    }
    return GestureDetector(
      onTap: _saving ? null : _choosePhoto,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
            width: 120, height: 120, color: kInk.withOpacity(0.85), child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.gear == null ? 'Add Gear' : 'Edit Gear',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              Center(
                child: Column(children: [
                  _photoPreview(),
                  TextButton(
                    onPressed: _saving ? null : _choosePhoto,
                    child: Text(
                        (_bytes != null || (_photoUrl ?? '').isNotEmpty)
                            ? 'Change photo'
                            : 'Add photo'),
                  ),
                ]),
              ),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _rate,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Daily rate (₱)'),
                validator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  return (n == null || n <= 0) ? 'Enter a valid rate' : null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _condition,
                decoration: const InputDecoration(labelText: 'Condition'),
                items: _conditions
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setState(() => _condition = v!),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: const TextStyle(color: kCrimson)),
                ),
              const SizedBox(height: 18),
              PrimaryFab(
                icon: _saving ? Icons.hourglass_top : Icons.check,
                label: _saving ? 'Saving...' : 'Save',
                onPressed: _save,
              ),
            ],
          ),
        ),
      );
}
