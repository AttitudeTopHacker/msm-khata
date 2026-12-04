import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import '../models/routine_entry.dart';
import '../services/routine_pdf_service.dart';
import '../services/routine_service.dart';
import '../services/theme_service.dart';
import '../widgets/unified_progress_modal.dart';
import 'engine_bharai_view_screen.dart';

class DailyRoutineScreen extends StatefulWidget {
  const DailyRoutineScreen({super.key});

  @override
  State<DailyRoutineScreen> createState() => _DailyRoutineScreenState();
}

class _DailyRoutineScreenState extends State<DailyRoutineScreen> {
  String _selectedCategoryFilter = 'all';
  DateTime? _selectedDateFilter;
  String _dateFilterMode = 'all'; // 'all', 'today', 'yesterday', 'custom'

  final List<Color> _paletteColors = const [
    Color(0xFF10B981), // Emerald
    Color(0xFF38BDF8), // Sky
    Color(0xFF8B5CF6), // Violet
    Color(0xFFF59E0B), // Amber
    Color(0xFFEC4899), // Pink
    Color(0xFF06B6D4), // Cyan
    Color(0xFFEF4444), // Red
    Color(0xFF84CC16), // Lime
    Color(0xFFA855F7), // Purple
    Color(0xFFF97316), // Orange
  ];

  final List<Map<String, dynamic>> _paletteIcons = const [
    {'key': 'agriculture', 'icon': Icons.agriculture_rounded},
    {'key': 'engine', 'icon': Icons.precision_manufacturing_rounded},
    {'key': 'water', 'icon': Icons.water_drop_rounded},
    {'key': 'car', 'icon': Icons.directions_car_rounded},
    {'key': 'shopping', 'icon': Icons.shopping_bag_rounded},
    {'key': 'work', 'icon': Icons.work_rounded},
    {'key': 'home', 'icon': Icons.home_rounded},
    {'key': 'fitness', 'icon': Icons.fitness_center_rounded},
    {'key': 'school', 'icon': Icons.school_rounded},
    {'key': 'construction', 'icon': Icons.construction_rounded},
    {'key': 'medical', 'icon': Icons.medical_services_rounded},
    {'key': 'restaurant', 'icon': Icons.restaurant_rounded},
    {'key': 'flight', 'icon': Icons.flight_takeoff_rounded},
    {'key': 'build', 'icon': Icons.build_rounded},
    {'key': 'computer', 'icon': Icons.computer_rounded},
    {'key': 'handshake', 'icon': Icons.handshake_rounded},
    {'key': 'payments', 'icon': Icons.payments_rounded},
  ];

  @override
  void initState() {
    super.initState();
    RoutineService.initialize().then((_) {
      if (mounted) setState(() {});
      RoutineService.fetchEntries().then((_) {
        if (mounted) setState(() {});
      });
      RoutineService.fetchCategories().then((_) {
        if (mounted) setState(() {});
      });
    });
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  List<RoutineEntry> _getFilteredEntries() {
    return RoutineService.cachedEntries.where((entry) {
      // Category filter
      if (_selectedCategoryFilter != 'all' && entry.categoryId != _selectedCategoryFilter) {
        return false;
      }

      // Date filter
      if (_dateFilterMode == 'today') {
        if (!_isSameDay(entry.date, DateTime.now())) return false;
      } else if (_dateFilterMode == 'yesterday') {
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        if (!_isSameDay(entry.date, yesterday)) return false;
      } else if (_dateFilterMode == 'custom' && _selectedDateFilter != null) {
        if (!_isSameDay(entry.date, _selectedDateFilter!)) return false;
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppAccentTheme>(
      valueListenable: ThemeService.accentNotifier,
      builder: (context, accent, _) {
        return ValueListenableBuilder<int>(
          valueListenable: RoutineService.dataVersion,
          builder: (context, _, __) {
            final filteredEntries = _getFilteredEntries();

            return Scaffold(
              backgroundColor: const Color(0xFF0F172A),
              appBar: AppBar(
                backgroundColor: const Color(0xFF0F172A),
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Daily Routine & Work Diary',
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Daily activity record and work log',
                      style: TextStyle(color: accent.light, fontSize: 11),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white70),
                    tooltip: 'Print Daily Routine PDF',
                    onPressed: () {
                      final filtered = _getFilteredEntries();
                      String dateDesc = 'All Dates';
                      if (_dateFilterMode == 'today') {
                        dateDesc = 'Today (${DateFormat('dd MMM').format(DateTime.now())})';
                      } else if (_dateFilterMode == 'yesterday') {
                        dateDesc = 'Yesterday';
                      } else if (_dateFilterMode == 'custom' && _selectedDateFilter != null) {
                        dateDesc = DateFormat('dd MMM yyyy').format(_selectedDateFilter!);
                      }

                      String catDesc = 'All Categories';
                      if (_selectedCategoryFilter != 'all') {
                        catDesc = RoutineService.getCategory(_selectedCategoryFilter).name;
                      }

                      UnifiedProgressModal.show(
                        context: context,
                        title: 'Exporting PDF Statement',
                        subtitle: 'Daily Routine & Work Diary',
                        icon: Icons.event_note_rounded,
                        iconColor: const Color(0xFF38BDF8),
                        task: (progress) async {
                          progress.update(status: 'Loading work diary logs ($dateDesc)...');
                          final entries = filtered.isNotEmpty ? filtered : await RoutineService.fetchEntries();

                          progress.update(status: 'Formatting routine diary layout...');
                          final bytes = await RoutinePdfService.generateRoutinePdfBytes(
                            entries: entries,
                            filterLabel: dateDesc,
                            categoryLabel: catDesc,
                          );

                          progress.update(status: 'Launching Print & Save Preview...');
                          final cleanDate = DateFormat('yyyyMMdd').format(DateTime.now());
                          await Printing.layoutPdf(
                            onLayout: (format) async => bytes,
                            name: 'MsmKhata_DailyRoutine_${cleanDate}.pdf',
                          );
                        },
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.category_rounded, color: Colors.white70),
                    tooltip: 'Manage Categories',
                    onPressed: () => _showManageCategoriesDialog(context, accent),
                  ),
                ],
              ),
              floatingActionButton: FloatingActionButton.extended(
                backgroundColor: _selectedCategoryFilter == 'engine_bharai'
                    ? const Color(0xFF06B6D4)
                    : accent.primary,
                foregroundColor: _selectedCategoryFilter == 'engine_bharai'
                    ? const Color(0xFF0F172A)
                    : Colors.white,
                elevation: 6,
                icon: Icon(
                  _selectedCategoryFilter == 'engine_bharai'
                      ? Icons.precision_manufacturing_rounded
                      : Icons.add_task_rounded,
                  size: 20,
                ),
                label: Text(
                  _selectedCategoryFilter == 'engine_bharai'
                      ? 'Add Bharai Time'
                      : 'Log Work Entry',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () => _selectedCategoryFilter == 'engine_bharai'
                    ? _showEngineBharaiSheet(context, accent)
                    : _showAddEditEntrySheet(context, accent),
              ),
              body: Column(
                children: [
                  // 1. Date Filter Bar
                  _buildDateFilterBar(accent),

                  // 2. Category Filter Chips
                  _buildCategoryFilterChips(accent),

                  const SizedBox(height: 8),

                  // 3. Summary Card (Engine & Bharai Feature Card when Engine tab selected, else Summary Stats)
                  if (_selectedCategoryFilter == 'engine_bharai')
                    _buildEngineBharaiFeatureCard(filteredEntries)
                  else
                    _buildSummaryStats(filteredEntries, accent),

                  // 4. Entries List
                  Expanded(
                    child: filteredEntries.isEmpty
                        ? _buildEmptyState(accent)
                        : _buildEntriesList(filteredEntries, accent),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Top Date Filter Bar
  Widget _buildDateFilterBar(AppAccentTheme accent) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF334155), width: 1),
      ),
      child: Row(
        children: [
          _buildDateTab('All Dates', 'all', accent),
          _buildDateTab('Aaj', 'today', accent),
          _buildDateTab('Kal', 'yesterday', accent),
          _buildCustomDateTab(accent),
        ],
      ),
    );
  }

  Widget _buildDateTab(String label, String mode, AppAccentTheme accent) {
    final isSelected = _dateFilterMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _dateFilterMode = mode;
            if (mode != 'custom') _selectedDateFilter = null;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? accent.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : const Color(0xFF94A3B8),
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCustomDateTab(AppAccentTheme accent) {
    final isSelected = _dateFilterMode == 'custom';
    final label = _selectedDateFilter != null
        ? DateFormat('dd MMM').format(_selectedDateFilter!)
        : 'Pick Date';

    return Expanded(
      child: GestureDetector(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: _selectedDateFilter ?? DateTime.now(),
            firstDate: DateTime(2020),
            lastDate: DateTime.now().add(const Duration(days: 365)),
            builder: (context, child) {
              return Theme(
                data: Theme.of(context).copyWith(
                  colorScheme: ColorScheme.dark(
                    primary: accent.primary,
                    surface: const Color(0xFF1E293B),
                    onSurface: Colors.white,
                  ),
                ),
                child: child!,
              );
            },
          );

          if (picked != null) {
            setState(() {
              _dateFilterMode = 'custom';
              _selectedDateFilter = picked;
            });
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? accent.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 13,
                color: isSelected ? Colors.white : const Color(0xFF94A3B8),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Horizontally scrollable Category Filter Chips
  Widget _buildCategoryFilterChips(AppAccentTheme accent) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          // "All" filter chip
          _buildCategoryFilterChip(
            id: 'all',
            label: 'All Categories',
            icon: Icons.dashboard_outlined,
            color: accent.light,
            isSelected: _selectedCategoryFilter == 'all',
          ),

          // Categories from RoutineService
          ...RoutineService.allCategories.map((cat) {
            return _buildCategoryFilterChip(
              id: cat.id,
              label: cat.name,
              icon: cat.iconData,
              color: cat.color,
              isSelected: _selectedCategoryFilter == cat.id,
            );
          }),

          // "+ Add Category" button
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: ActionChip(
              backgroundColor: const Color(0xFF1E293B),
              side: const BorderSide(color: Color(0xFF334155)),
              avatar: Icon(Icons.add_circle_outline_rounded, color: accent.light, size: 16),
              label: Text(
                'Nayi Category',
                style: TextStyle(color: accent.light, fontSize: 11, fontWeight: FontWeight.bold),
              ),
              onPressed: () => _showAddCategoryDialog(context, accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFilterChip({
    required String id,
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        selected: isSelected,
        backgroundColor: const Color(0xFF1E293B),
        selectedColor: color.withValues(alpha: 0.22),
        side: BorderSide(
          color: isSelected ? color : const Color(0xFF334155),
          width: isSelected ? 1.5 : 1,
        ),
        avatar: Icon(icon, color: isSelected ? color : const Color(0xFF94A3B8), size: 16),
        label: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFF94A3B8),
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        showCheckmark: false,
        onSelected: (_) {
          setState(() {
            _selectedCategoryFilter = id;
          });
        },
      ),
    );
  }

  /// Summary Stats Banner
  Widget _buildSummaryStats(List<RoutineEntry> entries, AppAccentTheme accent) {
    final totalCount = entries.length;
    final totalHours = entries.fold<double>(0.0, (sum, e) => sum + (e.hoursSpent ?? 0.0));
    final totalExpense = entries.fold<double>(0.0, (sum, e) => sum + (e.expense ?? 0.0));

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.light.withValues(alpha: 0.2), width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('Total Entries', '$totalCount', Icons.checklist_rounded, accent.light),
          Container(width: 1, height: 26, color: const Color(0xFF334155)),
          _buildStatItem('Hours Logged', '${totalHours.toStringAsFixed(1)} hrs', Icons.timer_outlined, const Color(0xFF38BDF8)),
          if (totalExpense > 0) ...[
            Container(width: 1, height: 26, color: const Color(0xFF334155)),
            _buildStatItem('Expense', '₹${totalExpense.toStringAsFixed(0)}', Icons.currency_rupee_rounded, const Color(0xFFF59E0B)),
          ],
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 9.5)),
          ],
        ),
      ],
    );
  }

  /// Clean Feature Card exclusively shown when Engine & Bharai category is active
  Widget _buildEngineBharaiFeatureCard(List<RoutineEntry> entries) {
    const cyan = Color(0xFF06B6D4);
    final totalMins = entries.fold<int>(
      0,
      (sum, e) => sum + ((e.hoursSpent ?? 0.0) * 60).round(),
    );
    final totalLabel = totalMins == 0 ? '0 mins' : RoutineEntry.formatDurationMinutes(totalMins);

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0F172A),
            cyan.withValues(alpha: 0.16),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cyan.withValues(alpha: 0.5), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: cyan.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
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
            child: const Icon(Icons.precision_manufacturing_rounded, color: cyan, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Saare Bharai Ka Total Time',
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  totalLabel,
                  style: const TextStyle(color: Color(0xFF67E8F9), fontSize: 21, fontWeight: FontWeight.bold, letterSpacing: -0.3),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entries.length} ${entries.length == 1 ? 'bharai record' : 'bharai records'}',
                  style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: cyan,
              foregroundColor: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EngineBharaiViewScreen()),
              );
            },
            icon: const Icon(Icons.visibility_rounded, size: 17),
            label: const Text('View', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// Empty State UI
  Widget _buildEmptyState(AppAccentTheme accent) {
    final isEngine = _selectedCategoryFilter == 'engine_bharai';
    const cyan = Color(0xFF06B6D4);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: (isEngine ? cyan : accent.primary).withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(color: (isEngine ? cyan : accent.light).withValues(alpha: 0.3)),
              ),
              child: Icon(
                isEngine ? Icons.precision_manufacturing_rounded : Icons.event_note_rounded,
                size: 40,
                color: isEngine ? cyan : accent.light,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isEngine ? 'No Engine & Bharai Records' : 'No Routine Entries Found',
              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              isEngine
                  ? 'Start time aur end time daal kar\napna bharai record save karein.'
                  : 'No routine entries found for this filter.\nTap below to log a new activity.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isEngine ? cyan : accent.primary,
                foregroundColor: isEngine ? const Color(0xFF0F172A) : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
              onPressed: () => isEngine
                  ? _showEngineBharaiSheet(context, accent)
                  : _showAddEditEntrySheet(context, accent),
              icon: Icon(isEngine ? Icons.add_rounded : Icons.add_task_rounded, size: 18),
              label: Text(
                isEngine ? 'Add Bharai Time' : 'Add New Work Entry',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// List of Routine Entries
  Widget _buildEntriesList(List<RoutineEntry> entries, AppAccentTheme accent) {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 90),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final category = RoutineService.getCategory(entry.categoryId);

        // Date header if date changes or first item
        final bool showDateHeader = index == 0 ||
            !_isSameDay(entry.date, entries[index - 1].date);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showDateHeader) _buildDateHeader(entry.date, accent),
            _buildEntryCard(entry, category, accent),
          ],
        );
      },
    );
  }

  /// Date Section Header
  Widget _buildDateHeader(DateTime date, AppAccentTheme accent) {
    String dateLabel;
    if (_isSameDay(date, DateTime.now())) {
      dateLabel = 'Aaj • Today (${DateFormat('dd MMM yyyy').format(date)})';
    } else if (_isSameDay(date, DateTime.now().subtract(const Duration(days: 1)))) {
      dateLabel = 'Kal • Yesterday (${DateFormat('dd MMM yyyy').format(date)})';
    } else {
      dateLabel = DateFormat('EEEE, dd MMMM yyyy').format(date);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6, left: 4),
      child: Row(
        children: [
          Icon(Icons.calendar_today_rounded, size: 12, color: accent.light),
          const SizedBox(width: 6),
          Text(
            dateLabel,
            style: TextStyle(
              color: accent.light,
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  /// Single Entry Card
  Widget _buildEntryCard(RoutineEntry entry, RoutineCategory category, AppAccentTheme accent) {
    final catColor = category.color;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: entry.isCompleted ? const Color(0xFF334155) : const Color(0xFFEF4444).withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => entry.categoryId == 'engine_bharai'
              ? _showEngineBharaiSheet(context, accent, entryToEdit: entry)
              : _showAddEditEntrySheet(context, accent, entryToEdit: entry),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category Icon Badge
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: catColor.withValues(alpha: 0.35), width: 1),
                  ),
                  child: Icon(category.iconData, color: catColor, size: 22),
                ),
                const SizedBox(width: 12),

                // Main Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title & Category Badge
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.categoryId == 'engine_bharai' ? entry.engineHeadline : entry.title,
                              maxLines: entry.categoryId == 'engine_bharai' ? 1 : null,
                              overflow: entry.categoryId == 'engine_bharai' ? TextOverflow.ellipsis : null,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                decoration: entry.isCompleted ? TextDecoration.none : TextDecoration.lineThrough,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: catColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: catColor.withValues(alpha: 0.3), width: 0.8),
                            ),
                            child: Text(
                              category.name,
                              style: TextStyle(color: catColor, fontSize: 9.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),

                      if (entry.categoryId == 'engine_bharai') ...[
                        const SizedBox(height: 3),
                        Text(
                          entry.engineSubtitle,
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ] else if (entry.notes != null && entry.notes!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          entry.notes!,
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],

                      const SizedBox(height: 8),

                      // Meta details: Time, Hours, Expense
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (entry.time != null && entry.time!.isNotEmpty)
                            _buildMetaBadge(Icons.access_time_rounded, entry.time!, const Color(0xFF94A3B8)),
                          if (entry.hoursSpent != null && entry.hoursSpent! > 0)
                            _buildMetaBadge(Icons.timer_outlined, RoutineEntry.formatHoursBadge(entry.hoursSpent!), const Color(0xFF38BDF8)),
                          if (entry.expense != null && entry.expense! > 0)
                            _buildMetaBadge(Icons.currency_rupee_rounded, '₹${entry.expense!.toStringAsFixed(0)} expense', const Color(0xFFF59E0B)),
                        ],
                      ),
                    ],
                  ),
                ),

                // Trailing 3-dot popup menu
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF64748B), size: 18),
                  color: const Color(0xFF1E293B),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onSelected: (val) async {
                    if (val == 'edit') {
                      if (entry.categoryId == 'engine_bharai') {
                        _showEngineBharaiSheet(context, accent, entryToEdit: entry);
                      } else {
                        _showAddEditEntrySheet(context, accent, entryToEdit: entry);
                      }
                    } else if (val == 'toggle') {
                      await RoutineService.updateEntry(entry.copyWith(isCompleted: !entry.isCompleted));
                    } else if (val == 'delete') {
                      _confirmDeleteEntry(context, entry);
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'toggle',
                      child: Row(
                        children: [
                          Icon(entry.isCompleted ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: const Color(0xFF10B981), size: 18),
                          const SizedBox(width: 8),
                          Text(entry.isCompleted ? 'Mark Pending' : 'Mark Completed', style: const TextStyle(color: Colors.white, fontSize: 12)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_rounded, color: Color(0xFF38BDF8), size: 18),
                          const SizedBox(width: 8),
                          Text('Edit Entry', style: TextStyle(color: Colors.white, fontSize: 12)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 18),
                          const SizedBox(width: 8),
                          Text('Delete Entry', style: TextStyle(color: Color(0xFFEF4444), fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetaBadge(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 3),
        Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w500)),
      ],
    );
  }

  /// Confirm Entry Deletion
  void _confirmDeleteEntry(BuildContext context, RoutineEntry entry) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete Entry?', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete "${entry.title}"?', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () async {
              Navigator.pop(ctx);
              await RoutineService.deleteEntry(entry.id);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// Simple & Clean Manual Engine & Bharai Form (Date, Start Time, End Time, Total Time, Optional Label)
  void _showEngineBharaiSheet(
    BuildContext context,
    AppAccentTheme accent, {
    RoutineEntry? entryToEdit,
  }) {
    const cyan = Color(0xFF06B6D4);
    final isEditing = entryToEdit != null;
    final parsedRange = _parseTimeRange(entryToEdit?.time);
    final nowTime = TimeOfDay.now();

    DateTime selectedDate = entryToEdit?.date ?? (_selectedDateFilter ?? DateTime.now());
    TimeOfDay startTime = parsedRange?.start ??
        TimeOfDay(hour: (nowTime.hour - 1).clamp(0, 23), minute: nowTime.minute);
    TimeOfDay endTime = parsedRange?.end ?? nowTime;

    final titleController = TextEditingController(
      text: entryToEdit != null && entryToEdit.title != 'Engine Bharai'
          ? entryToEdit.title
          : '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetContext, setModalState) {
            final durationMins = _calculateDurationMinutes(startTime, endTime);
            final isOvernight = (endTime.hour * 60 + endTime.minute) <
                (startTime.hour * 60 + startTime.minute);

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
                left: 18,
                right: 18,
                top: 14,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                border: Border.all(color: cyan.withValues(alpha: 0.45), width: 1.5),
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFF475569),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Clean Header
                    Row(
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
                            isEditing ? 'Edit Bharai Time' : 'Record Engine & Bharai',
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Date Picker
                    const Text('Date', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                    const SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: ColorScheme.dark(
                                  primary: cyan,
                                  surface: const Color(0xFF1E293B),
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setModalState(() => selectedDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.calendar_month_rounded, color: cyan, size: 17),
                                const SizedBox(width: 10),
                                Text(
                                  DateFormat('EEE, dd MMM yyyy').format(selectedDate),
                                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const Text('Change', style: TextStyle(color: Color(0xFF67E8F9), fontSize: 11, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Start Time & End Time Pickers
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Start Time (Kab Start Hua) *', style: TextStyle(color: Color(0xFF10B981), fontSize: 11.5, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: startTime,
                                    helpText: 'Start Time',
                                  );
                                  if (picked != null) {
                                    setModalState(() => startTime = picked);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.play_circle_outline_rounded, color: Color(0xFF10B981), size: 18),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatTime12h(startTime),
                                        style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('End Time (Kab Band Hua) *', style: TextStyle(color: Color(0xFFFCA5A5), fontSize: 11.5, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: endTime,
                                    helpText: 'End Time',
                                  );
                                  if (picked != null) {
                                    setModalState(() => endTime = picked);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.45)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.stop_circle_outlined, color: Color(0xFFEF4444), size: 18),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatTime12h(endTime),
                                        style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Auto-Calculated Total Time Card
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                        color: cyan.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: cyan.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.av_timer_rounded, color: cyan, size: 20),
                              const SizedBox(width: 9),
                              Text(
                                isOvernight ? 'Total Time (Overnight)' : 'Total Time',
                                style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          Text(
                            durationMins == 0 ? '0 mins' : _formatDurationLabel(durationMins),
                            style: const TextStyle(color: Color(0xFF67E8F9), fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Optional Title / Khet Name
                    const Text('Bharai / Khet Name (Optional)', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: titleController,
                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'e.g. Jhade me bharai (Khali chhodne par "Engine Bharai")',
                        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                        filled: true,
                        fillColor: const Color(0xFF1E293B),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: cyan,
                          foregroundColor: const Color(0xFF0F172A),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 4,
                        ),
                        onPressed: () async {
                          if (durationMins <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Start time aur End time alag-alag chuniye.'),
                                backgroundColor: Color(0xFFEF4444),
                              ),
                            );
                            return;
                          }

                          final rawTitle = titleController.text.trim();
                          final title = rawTitle.isNotEmpty ? rawTitle : 'Engine Bharai';
                          final double hours = double.parse((durationMins / 60.0).toStringAsFixed(2));
                          final formattedRange = '${_formatTime12h(startTime)} - ${_formatTime12h(endTime)}';

                          if (isEditing) {
                            await RoutineService.updateEntry(
                              entryToEdit.copyWith(
                                title: title,
                                categoryId: 'engine_bharai',
                                categoryName: 'Engine & Bharai',
                                date: selectedDate,
                                time: formattedRange,
                                hoursSpent: hours,
                              ),
                            );
                          } else {
                            await RoutineService.addEntry(
                              title: title,
                              categoryId: 'engine_bharai',
                              categoryName: 'Engine & Bharai',
                              date: selectedDate,
                              time: formattedRange,
                              hoursSpent: hours,
                            );
                          }

                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                        },
                        child: Text(
                          isEditing ? 'Update Bharai Time' : 'Save Bharai Time',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Add / Edit Regular Work Entry Bottom Sheet
  void _showAddEditEntrySheet(BuildContext context, AppAccentTheme accent, {RoutineEntry? entryToEdit}) {
    final isEditing = entryToEdit != null;
    final titleController = TextEditingController(text: entryToEdit?.title ?? '');
    final hoursController = TextEditingController(text: entryToEdit?.hoursSpent?.toString() ?? '');
    final expenseController = TextEditingController(text: entryToEdit?.expense?.toString() ?? '');
    final notesController = TextEditingController(text: entryToEdit?.notes ?? '');

    String selectedCatId = entryToEdit?.categoryId ??
        (_selectedCategoryFilter != 'all' ? _selectedCategoryFilter : RoutineService.allCategories.first.id);

    DateTime selectedDate = entryToEdit?.date ?? (_selectedDateFilter ?? DateTime.now());
    TimeOfDay? selectedTime = entryToEdit?.time != null
        ? _parseTimeOfDay(entryToEdit!.time!)
        : TimeOfDay.now();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetContext, setModalState) {
            final category = RoutineService.getCategory(selectedCatId);

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
                left: 18,
                right: 18,
                top: 14,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                border: Border.all(color: accent.light.withValues(alpha: 0.35), width: 1.5),
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag Handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFF475569),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Sheet Title
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? 'Edit Work Entry' : 'Log New Work Entry',
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Title Input
                    const Text('Task Title / Activity *', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: titleController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'e.g. Field irrigation, Equipment maintenance, Procurement...',
                        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                        filled: true,
                        fillColor: const Color(0xFF1E293B),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Category Selector
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Category Chuniye *', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                        GestureDetector(
                          onTap: () {
                            _showAddCategoryDialog(context, accent, onAdded: (newCat) {
                              setModalState(() {
                                selectedCatId = newCat.id;
                              });
                            });
                          },
                          child: Text(
                            '+ Nayi Category',
                            style: TextStyle(color: accent.light, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: RoutineService.allCategories.map((cat) {
                          final isSelected = cat.id == selectedCatId;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              selected: isSelected,
                              backgroundColor: const Color(0xFF1E293B),
                              selectedColor: cat.color.withValues(alpha: 0.25),
                              side: BorderSide(
                                color: isSelected ? cat.color : const Color(0xFF334155),
                                width: isSelected ? 1.5 : 1,
                              ),
                              avatar: Icon(cat.iconData, color: isSelected ? cat.color : const Color(0xFF94A3B8), size: 15),
                              label: Text(
                                cat.name,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                                  fontSize: 11,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                              onSelected: (_) {
                                if (cat.id == 'engine_bharai' && !isEditing) {
                                  Navigator.pop(sheetContext);
                                  _showEngineBharaiSheet(context, accent);
                                  return;
                                }
                                setModalState(() {
                                  selectedCatId = cat.id;
                                });
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Date & Time pickers
                    Row(
                      children: [
                        // Date
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Date', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: selectedDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime.now().add(const Duration(days: 365)),
                                    builder: (context, child) {
                                      return Theme(
                                        data: Theme.of(context).copyWith(
                                          colorScheme: ColorScheme.dark(
                                            primary: accent.primary,
                                            surface: const Color(0xFF1E293B),
                                          ),
                                        ),
                                        child: child!,
                                      );
                                    },
                                  );
                                  if (picked != null) {
                                    setModalState(() {
                                      selectedDate = picked;
                                    });
                                  }
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.calendar_month_rounded, color: accent.light, size: 16),
                                      const SizedBox(width: 8),
                                      Text(
                                        DateFormat('dd MMM yyyy').format(selectedDate),
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Time
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Waqt / Time (Optional)', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: selectedTime ?? TimeOfDay.now(),
                                  );
                                  if (picked != null) {
                                    setModalState(() {
                                      selectedTime = picked;
                                    });
                                  }
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.access_time_rounded, color: accent.light, size: 16),
                                      const SizedBox(width: 8),
                                      Text(
                                        selectedTime != null ? _formatTime12h(selectedTime!) : 'Set Time',
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Hours spent & Expense (Optional)
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Kitne Ghante Laga? (hrs)', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: hoursController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: InputDecoration(
                                  hintText: 'e.g. 2.5',
                                  hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                                  filled: true,
                                  fillColor: const Color(0xFF1E293B),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                  prefixIcon: const Icon(Icons.timer_outlined, color: Color(0xFF38BDF8), size: 16),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Expense Incurred? (₹)', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: expenseController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: InputDecoration(
                                  hintText: 'e.g. 500',
                                  hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                                  filled: true,
                                  fillColor: const Color(0xFF1E293B),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                  prefixIcon: const Icon(Icons.currency_rupee_rounded, color: Color(0xFFF59E0B), size: 16),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Notes / Description
                    const Text('Remarks / Description (Optional)', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: notesController,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Additional details or notes about this activity...',
                        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                        filled: true,
                        fillColor: const Color(0xFF1E293B),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 4,
                        ),
                        onPressed: () async {
                          final title = titleController.text.trim();
                          if (title.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter a task title or activity name.'),
                                backgroundColor: Color(0xFFEF4444),
                              ),
                            );
                            return;
                          }

                          final hours = double.tryParse(hoursController.text.trim());
                          final expense = double.tryParse(expenseController.text.trim());
                          final formattedTime = selectedTime != null ? _formatTime12h(selectedTime!) : null;

                          if (isEditing) {
                            await RoutineService.updateEntry(
                              entryToEdit.copyWith(
                                title: title,
                                categoryId: category.id,
                                categoryName: category.name,
                                date: selectedDate,
                                time: formattedTime,
                                hoursSpent: hours,
                                expense: expense,
                                notes: notesController.text.trim(),
                              ),
                            );
                          } else {
                            await RoutineService.addEntry(
                              title: title,
                              categoryId: category.id,
                              categoryName: category.name,
                              date: selectedDate,
                              time: formattedTime,
                              hoursSpent: hours,
                              expense: expense,
                              notes: notesController.text.trim(),
                            );
                          }

                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                        },
                        child: Text(
                          isEditing ? 'Update Work Entry' : 'Save Work Entry',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatTime12h(TimeOfDay t) {
    return DateFormat('hh:mm a').format(DateTime(2026, 1, 1, t.hour, t.minute));
  }

  int _calculateDurationMinutes(TimeOfDay start, TimeOfDay end) {
    final startMin = start.hour * 60 + start.minute;
    var endMin = end.hour * 60 + end.minute;
    if (endMin < startMin) {
      endMin += 24 * 60;
    }
    return endMin - startMin;
  }

  String _formatDurationLabel(int totalMinutes) {
    final hrs = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    if (hrs == 0) return '$mins mins';
    if (mins == 0) return '$hrs hr${hrs == 1 ? '' : 's'}';
    return '$hrs hr${hrs == 1 ? '' : 's'} $mins min${mins == 1 ? '' : 's'}';
  }

  ({TimeOfDay start, TimeOfDay end})? _parseTimeRange(String? timeStr) {
    if (timeStr == null || timeStr.trim().isEmpty) return null;
    final sep = timeStr.contains(' - ')
        ? ' - '
        : (timeStr.contains(' → ') ? ' → ' : null);
    if (sep == null) return null;
    final parts = timeStr.split(sep);
    if (parts.length != 2) return null;
    final start = _parseTimeOfDay(parts[0].trim());
    final end = _parseTimeOfDay(parts[1].trim());
    if (start == null || end == null) return null;
    return (start: start, end: end);
  }

  TimeOfDay? _parseTimeOfDay(String timeStr) {
    final clean = timeStr.trim();
    for (final fmt in [DateFormat('hh:mm a'), DateFormat.jm(), DateFormat('HH:mm')]) {
      try {
        final dt = fmt.parseStrict(clean);
        return TimeOfDay(hour: dt.hour, minute: dt.minute);
      } catch (_) {}
    }
    return null;
  }

  /// Add Custom Category Dialog
  void _showAddCategoryDialog(BuildContext context, AppAccentTheme accent, {ValueChanged<RoutineCategory>? onAdded}) {
    final nameController = TextEditingController();
    Color selectedColor = _paletteColors.first;
    String selectedIconKey = _paletteIcons.first['key'] as String;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(
            children: [
              Icon(Icons.new_label_rounded, color: accent.light, size: 22),
              const SizedBox(width: 8),
              const Text('Create New Category', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Category Name', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                const SizedBox(height: 6),
                TextField(
                  controller: nameController,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'e.g. Fitness & Health, Studies, Construction, Farming...',
                    hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                    filled: true,
                    fillColor: const Color(0xFF0F172A),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),

                // Color Picker
                const Text('Colour', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _paletteColors.map((c) {
                    final isSel = c.value == selectedColor.value;
                    return GestureDetector(
                      onTap: () => setDialogState(() => selectedColor = c),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(color: isSel ? Colors.white : Colors.transparent, width: 2),
                        ),
                        child: isSel ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // Icon Picker
                const Text('Icon Chuniye', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _paletteIcons.map((item) {
                    final key = item['key'] as String;
                    final icon = item['icon'] as IconData;
                    final isSel = key == selectedIconKey;
                    return GestureDetector(
                      onTap: () => setDialogState(() => selectedIconKey = key),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: isSel ? selectedColor.withValues(alpha: 0.3) : const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: isSel ? selectedColor : const Color(0xFF334155)),
                        ),
                        child: Icon(icon, size: 18, color: isSel ? selectedColor : const Color(0xFF94A3B8)),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel', style: TextStyle(color: Color(0xFF94A3B8))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: accent.primary),
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;

                final colorHex = '#${selectedColor.value.toRadixString(16).substring(2)}';
                final newCat = await RoutineService.addCustomCategory(
                  name: name,
                  iconKey: selectedIconKey,
                  colorHex: colorHex,
                );

                Navigator.pop(dialogCtx);
                if (onAdded != null) onAdded(newCat);
                if (mounted) setState(() {});
              },
              child: const Text('Save Category', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  /// Dialog to view/delete custom categories
  void _showManageCategoriesDialog(BuildContext context, AppAccentTheme accent) {
    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final customList = RoutineService.allCategories.where((c) => c.isCustom).toList();

          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Categories', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('5 Inbuilt Categories (Default):', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: RoutineService.defaultCategories.map((c) {
                      return Chip(
                        backgroundColor: const Color(0xFF0F172A),
                        side: BorderSide(color: c.color.withValues(alpha: 0.5)),
                        avatar: Icon(c.iconData, size: 14, color: c.color),
                        label: Text(c.name, style: TextStyle(color: c.color, fontSize: 10.5, fontWeight: FontWeight.bold)),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Your Custom Categories:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                        onPressed: () {
                          Navigator.pop(dialogCtx);
                          _showAddCategoryDialog(context, accent);
                        },
                        icon: Icon(Icons.add, size: 14, color: accent.light),
                        label: Text('Add New', style: TextStyle(color: accent.light, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  if (customList.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('No custom categories created yet.', style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                    )
                  else
                    ...customList.map((cat) {
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(cat.iconData, color: cat.color, size: 20),
                        title: Text(cat.name, style: const TextStyle(color: Colors.white, fontSize: 13)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 18),
                          onPressed: () async {
                            await RoutineService.deleteCustomCategory(cat.id);
                            setDialogState(() {});
                            if (mounted) setState(() {});
                          },
                        ),
                      );
                    }),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Close', style: TextStyle(color: Color(0xFF94A3B8))),
              ),
            ],
          );
        },
      ),
    );
  }
}

