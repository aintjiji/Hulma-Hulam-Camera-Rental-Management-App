import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:table_calendar/table_calendar.dart' show isSameDay;
import 'package:provider/provider.dart';
import '../../models.dart';
import '../../store.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.monthly;
  DateTimeRange? _custom; // user-picked start/end; overrides the period tabs

  Future<void> _pickRange(AppStore store) async {
    final now = DateTime.now();
    final (a, b) = store.periodRange(_period);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: _custom ?? DateTimeRange(start: a, end: b),
      helpText: 'Select start and end date',
      saveText: 'Apply',
    );
    if (picked != null) setState(() => _custom = picked);
  }

  static const _shades = [
    Color(0xFFA51C1C),
    Color(0xFFC96A6A),
    Color(0xFF8A2A2A),
    Color(0xFFD99A9A),
    Color(0xFF5E1212),
  ];

  String _rangeLabel(AppStore s) {
    final c = _custom;
    if (c != null) {
      return isSameDay(c.start, c.end)
          ? dateFmt.format(c.start)
          : '${dateFmt.format(c.start)} – ${dateFmt.format(c.end)}';
    }
    final (a, b) = s.periodRange(_period);
    final f = DateFormat('MMM d');
    return _period == ReportPeriod.daily
        ? dateFmt.format(a)
        : '${f.format(a)} – ${dateFmt.format(b)}';
  }

  Future<void> _exportPdf(AppStore store, ReportData d) async {
    final doc = pw.Document();
    final top = d.incomeByGear.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    String money(double v) => 'PHP ${NumberFormat('#,##0').format(v)}';
    doc.addPage(pw.MultiPage(
      build: (_) => [
        pw.Text('HULMA HULAM - Financial Report',
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text('${_custom != null ? 'CUSTOM RANGE' : _period.name.toUpperCase()}  |  ${_rangeLabel(store)}'),
        pw.SizedBox(height: 16),
        pw.Text('Total rentals: ${d.rentals}'),
        pw.Text('Total income: ${money(d.income)}'),
        pw.Text('Paid: ${money(d.paid)}'),
        pw.Text('Unpaid: ${money(d.unpaid)}'),
        pw.SizedBox(height: 16),
        pw.Text('Income per equipment',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          headers: ['Equipment', 'Income'],
          data: [for (final e in top) [e.key, money(e.value)]],
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
        ),
      ],
    ));
    await Printing.layoutPdf(
      name: 'HulmaHulam_${_custom != null ? 'custom' : _period.name}_report.pdf',
      onLayout: (_) async => doc.save(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final d = _custom != null
        ? store.reportRange(_custom!.start, _custom!.end)
        : store.report(_period);
    final top = d.incomeByGear.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final chartItems = top.take(5).toList();
    final maxY = chartItems.isEmpty ? 1.0 : chartItems.first.value * 1.2;

    return Scaffold(
      appBar: AppBar(title: const Text('Financial Reports')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              children: [
                SegmentedButton<ReportPeriod>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.4),
                    selectedBackgroundColor: Colors.white,
                    selectedForegroundColor: kCrimson,
                  ),
                  segments: const [
                    ButtonSegment(value: ReportPeriod.daily, label: Text('Daily')),
                    ButtonSegment(value: ReportPeriod.weekly, label: Text('Weekly')),
                    ButtonSegment(value: ReportPeriod.monthly, label: Text('Monthly')),
                  ],
                  emptySelectionAllowed: true,
                  selected: _custom != null ? <ReportPeriod>{} : {_period},
                  onSelectionChanged: (s) {
                    if (s.isEmpty) return; // tapping the active tab: keep it
                    setState(() {
                      _period = s.first;
                      _custom = null; // back to the preset period
                    });
                  },
                ),
                const SizedBox(height: 10),
                GlassCard(
                  onTap: () => _pickRange(store),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Icon(Icons.date_range,
                          color: _custom != null ? kCrimson : Colors.black54),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _custom == null
                              ? 'Custom date range (start – end)'
                              : _rangeLabel(store),
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _custom != null ? kCrimson : Colors.black87),
                        ),
                      ),
                      if (_custom != null)
                        IconButton(
                          tooltip: 'Clear custom range',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _custom = null),
                        )
                      else
                        const Icon(Icons.chevron_right, color: Colors.black38),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total Income', style: TextStyle(color: Colors.black54)),
                      Text(peso.format(d.income),
                          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
                      Text(_rangeLabel(store),
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
                GlassCard(
                    child: Text('Total Rentals: ${d.rentals}',
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                GlassCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Paid: ${peso.format(d.paid)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, color: Color(0xFF2E9E4F))),
                      Text('Unpaid: ${peso.format(d.unpaid)}',
                          style: const TextStyle(fontWeight: FontWeight.w600, color: kCrimson)),
                    ],
                  ),
                ),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Top Earning Gear',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      if (chartItems.isEmpty)
                        const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: Text('No income in this period')))
                      else ...[
                        SizedBox(
                          height: 170,
                          child: BarChart(BarChartData(
                            maxY: maxY,
                            gridData: const FlGridData(drawVerticalLine: false),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(),
                              rightTitles: const AxisTitles(),
                              leftTitles: const AxisTitles(),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (v, _) => Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text('${v.toInt() + 1}',
                                        style: const TextStyle(fontSize: 12)),
                                  ),
                                ),
                              ),
                            ),
                            barGroups: [
                              for (var i = 0; i < chartItems.length; i++)
                                BarChartGroupData(x: i, barRods: [
                                  BarChartRodData(
                                    toY: chartItems[i].value,
                                    width: 26,
                                    color: _shades[i % _shades.length],
                                    borderRadius:
                                        const BorderRadius.vertical(top: Radius.circular(6)),
                                  )
                                ]),
                            ],
                          )),
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < chartItems.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(children: [
                              Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                      color: _shades[i % _shades.length],
                                      shape: BoxShape.circle)),
                              const SizedBox(width: 8),
                              Expanded(child: Text('${i + 1}. ${chartItems[i].key}')),
                              Text(peso.format(chartItems[i].value),
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                            ]),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: kCrimsonDark,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                ),
                onPressed: () => _exportPdf(store, d),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Export PDF',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
