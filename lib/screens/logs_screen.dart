import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Shared activity log: every signed-in user sees every user's changes.
class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key});
  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  String? _filter; // null = all, else added | changed | removed

  static final _timeFmt = DateFormat('MMM d, yyyy · h:mm a');

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = FirebaseFirestore
      .instance
      .collection('logs')
      .orderBy('createdAt', descending: true)
      .limit(300)
      .snapshots();

  (IconData, Color) _style(String action) => switch (action) {
        'added' => (Icons.add_circle, const Color(0xFF2E9E4F)),
        'removed' => (Icons.remove_circle, kCrimson),
        _ => (Icons.edit, const Color(0xFFE08A1E)),
      };

  DateTime _time(Map<String, dynamic> d) {
    final t = d['createdAt'];
    if (t is Timestamp) return t.toDate();
    final ms = d['clientTime'];
    return DateTime.fromMillisecondsSinceEpoch(ms is int ? ms : 0);
  }

  @override
  Widget build(BuildContext context) => AppBackdrop(
        child: Scaffold(
          appBar: AppBar(title: const Text('Activity Logs')),
          body: Column(
            children: [
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _chip('All', null),
                    _chip('Added', 'added'),
                    _chip('Changed', 'changed'),
                    _chip('Removed', 'removed'),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _stream,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return EmptyState(
                          'Could not load logs.\n${snap.error}\n\nCheck that the latest firestore.rules are published.');
                    }
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snap.data!.docs
                        .map((d) => d.data())
                        .where((d) => _filter == null || d['action'] == _filter)
                        .toList();
                    if (docs.isEmpty) return const EmptyState('No activity yet');
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      itemCount: docs.length,
                      itemBuilder: (_, i) => _entry(docs[i]),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );

  Widget _chip(String label, String? value) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _filter == value,
          selectedColor: Colors.white,
          backgroundColor: Colors.white.withOpacity(0.4),
          side: BorderSide.none,
          onSelected: (_) => setState(() => _filter = value),
        ),
      );

  Widget _entry(Map<String, dynamic> d) {
    final action = (d['action'] ?? 'changed') as String;
    final (icon, color) = _style(action);
    final who = (d['userName'] as String?)?.isNotEmpty == true
        ? '${d['userName']} (${d['userEmail']})'
        : '${d['userEmail'] ?? 'Unknown user'}';
    final details = (d['details'] ?? '') as String;
    return GlassCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${action[0].toUpperCase()}${action.substring(1)} '
                  '${(d['entity'] ?? '').toString().toLowerCase()}',
                  style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
                ),
                Text('${d['title'] ?? ''}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                if (details.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(details, style: const TextStyle(color: Colors.black87)),
                  ),
                const SizedBox(height: 6),
                Text('by $who',
                    style: const TextStyle(fontSize: 12, color: Colors.black54)),
                Text(_timeFmt.format(_time(d)),
                    style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
