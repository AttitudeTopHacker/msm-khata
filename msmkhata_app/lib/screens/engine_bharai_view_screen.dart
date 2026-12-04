import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import '../models/routine_entry.dart';
import '../services/routine_pdf_service.dart';
import '../services/routine_service.dart';
import '../widgets/unified_progress_modal.dart';

/// Full-page View for Engine & Bharai records with live search and dynamic total runtime card.
class EngineBharaiViewScreen extends StatefulWidget {
  const EngineBharaiViewScreen({super.key});

  @override
  State<EngineBharaiViewScreen> createState() => _EngineBharaiViewScreenState();
}

class _EngineBharaiViewScreenState extends State<EngineBharaiViewScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<RoutineEntry> _getMatchingEntries() {
    final allEngineEntries = RoutineService.cachedEntries
        .where((e) => e.categoryId == 'engine_bharai')
        .toList();

    final trimmed = _query.trim().toLowerCase();
    if (trimmed.isEmpty) return allEngineEntries;

    final queryTokens = trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    return allEngineEntries.where((entry) {
      final dateStr = DateFormat('dd MMM yyyy EEEE').format(entry.date).toLowerCase();
      final haystack = [
        entry.title,
        entry.notes ?? '',
        entry.time ?? '',
        dateStr,
      ].join(' ').toLowerCase();
      return queryTokens.every((token) => haystack.contains(token));
    }).toList();
  }

  void _showEntryFullDetailsDialog(RoutineEntry entry) {
    const cyan = Color(0xFF06B6D4);
    final durationStr = entry.hoursSpent != null && entry.hoursSpent! > 0
        ? RoutineEntry.formatHoursBadge(entry.hoursSpent!)
        : '0 mins';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cyan.withValues(alpha: 0.45), width: 1.2),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: cyan.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.precision_manufacturing_rounded, color: cyan, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                entry.engineHeadline,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.title,
              style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 14),
            _buildDetailRow(Icons.calendar_today_rounded, 'Date', DateFormat('EEE, dd MMM yyyy').format(entry.date), const Color(0xFF94A3B8)),
            if (entry.time != null && entry.time!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _buildDetailRow(Icons.access_time_rounded, 'Time', entry.time!, const Color(0xFF67E8F9)),
            ],
            const SizedBox(height: 8),
            _buildDetailRow(Icons.timer_outlined, 'Total Time', durationStr, const Color(0xFF38BDF8)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, Color valueColor) {
    return Row(
      children: [
        Icon(icon, size: 15, color: valueColor),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
        Expanded(
          child: Text(
            value,
            style: TextStyle(color: valueColor, fontSize: 12.5, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const cyan = Color(0xFF06B6D4);

    return ValueListenableBuilder<int>(
      valueListenable: RoutineService.dataVersion,
      builder: (context, _, __) {
        final results = _getMatchingEntries();
        final totalMinutes = results.fold<int>(
          0,
          (sum, e) => sum + ((e.hoursSpent ?? 0.0) * 60).round(),
        );
        final totalTimeLabel = totalMinutes == 0
            ? '0 mins'
            : RoutineEntry.formatDurationMinutes(totalMinutes);
        final totalHoursDecimal = (totalMinutes / 60.0).toStringAsFixed(2);
        final trimmedQuery = _query.trim();

        return Scaffold(
          backgroundColor: const Color(0xFF0F172A),
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F172A),
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Engine & Bharai Summary',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Search khet & total runtime',
                  style: TextStyle(color: cyan, fontSize: 11),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Print / Export Filtered PDF',
                icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white70),
                onPressed: () {
                  final filterLabel = trimmedQuery.isEmpty ? 'All Records' : 'Search: $trimmedQuery';
                  UnifiedProgressModal.show(
                    context: context,
                    title: 'Exporting Bharai PDF',
                    subtitle: filterLabel,
                    icon: Icons.precision_manufacturing_rounded,
                    iconColor: cyan,
                    task: (progress) async {
                      progress.update(status: 'Formatting Engine & Bharai report...');
                      final bytes = await RoutinePdfService.generateRoutinePdfBytes(
                        entries: results,
                        filterLabel: filterLabel,
                        categoryLabel: 'Engine & Bharai',
                      );
                      progress.update(status: 'Launching Print & Save Preview...');
                      final cleanDate = DateFormat('yyyyMMdd').format(DateTime.now());
                      await Printing.layoutPdf(
                        onLayout: (format) async => bytes,
                        name: 'MsmKhata_EngineBharai_$cleanDate.pdf',
                      );
                    },
                  );
                },
              ),
            ],
          ),
          body: Column(
            children: [
              // 1. Live Search Input
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (val) => setState(() => _query = val),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Search khet, naam ya date (e.g. jhade, babu)...',
                    hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: cyan, size: 20),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8), size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF334155)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: cyan, width: 1.4),
                    ),
                  ),
                ),
              ),

              // 2. Dynamic Total Time Card (updates live according to search results)
              Container(
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF1E293B),
                      cyan.withValues(alpha: 0.16),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cyan.withValues(alpha: 0.5), width: 1.2),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: cyan.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: cyan.withValues(alpha: 0.4)),
                      ),
                      child: const Icon(Icons.av_timer_rounded, color: cyan, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trimmedQuery.isEmpty
                                ? 'Saare Bharai Ka Total Time'
                                : 'Search Result Total ("$trimmedQuery")',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            totalTimeLabel,
                            style: const TextStyle(
                              color: Color(0xFF67E8F9),
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${results.length} ${results.length == 1 ? 'record' : 'records'}  •  $totalHoursDecimal hrs',
                            style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Matching Entries List (Uniform Height Cards)
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.search_off_rounded, size: 44, color: cyan.withValues(alpha: 0.5)),
                            const SizedBox(height: 10),
                            Text(
                              trimmedQuery.isEmpty
                                  ? 'Koi Engine & Bharai record nahi mila'
                                  : '"$trimmedQuery" ke liye koi record nahi mila',
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                        itemCount: results.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final entry = results[index];
                          return _buildUniformBharaiCard(entry, cyan);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUniformBharaiCard(RoutineEntry entry, Color cyan) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF334155), width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showEntryFullDetailsDialog(entry),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: cyan.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cyan.withValues(alpha: 0.35), width: 1),
                  ),
                  child: Icon(Icons.precision_manufacturing_rounded, color: cyan, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Line 1: 3-word Headline + Date pill
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.engineHeadline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: cyan.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: cyan.withValues(alpha: 0.3), width: 0.8),
                            ),
                            child: Text(
                              DateFormat('dd MMM yyyy').format(entry.date),
                              style: TextStyle(color: cyan, fontSize: 9.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),

                      // Line 2: Small 1-line full string (keeps uniform card height)
                      Text(
                        entry.engineSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                      ),
                      const SizedBox(height: 7),

                      // Line 3: Time Range & Total Time
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          if (entry.time != null && entry.time!.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF94A3B8)),
                                const SizedBox(width: 4),
                                Text(
                                  entry.time!,
                                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10.5, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          if (entry.hoursSpent != null && entry.hoursSpent! > 0)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.timer_outlined, size: 12, color: Color(0xFF38BDF8)),
                                const SizedBox(width: 4),
                                Text(
                                  RoutineEntry.formatHoursBadge(entry.hoursSpent!),
                                  style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 10.5, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
