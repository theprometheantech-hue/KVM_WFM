import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_colors.dart';
import '../core/localization/language_service.dart';
import '../data/services/api_service.dart';
import '../data/services/tracker_service.dart';

class ShiftAttendanceScreen extends StatefulWidget {
  final String? employeeId;
  final String? employeeName;

  const ShiftAttendanceScreen({
    super.key,
    this.employeeId,
    this.employeeName,
  });

  @override
  State<ShiftAttendanceScreen> createState() => _ShiftAttendanceScreenState();
}

class _ShiftAttendanceScreenState extends State<ShiftAttendanceScreen> {
  final tracker = TrackerService();
  final _searchCtrl = TextEditingController();

  String _rangePreset = '30D'; // TODAY | 7D | 30D | CUSTOM
  late DateTime _startDate;
  late DateTime _endDate;
  bool _loading = true;
  List<Map<String, dynamic>> _shifts = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _endDate = now;
    _startDate = now.subtract(const Duration(days: 29));
    _loadShifts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadShifts() async {
    setState(() => _loading = true);
    final zone = tracker.isSupervisorRestricted ? tracker.currentHrmsZone : null;
    final res = await ApiService.fetchShiftLogs(
      employeeId: widget.employeeId,
      zone: widget.employeeId == null ? zone : null,
      startDate: _fmtDate(_startDate),
      endDate: _fmtDate(_endDate),
    );
    if (!mounted) return;
    setState(() {
      _shifts = res ?? [];
      _loading = false;
    });
  }

  void _applyPreset(String preset) {
    final now = DateTime.now();
    setState(() {
      _rangePreset = preset;
      _endDate = now;
      if (preset == 'TODAY') {
        _startDate = now;
      } else if (preset == '7D') {
        _startDate = now.subtract(const Duration(days: 6));
      } else if (preset == '30D') {
        _startDate = now.subtract(const Duration(days: 29));
      }
    });
    _loadShifts();
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
    );
    if (picked != null && mounted) {
      setState(() {
        _rangePreset = 'CUSTOM';
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _loadShifts();
    }
  }

  List<Map<String, dynamic>> get _filteredShifts {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _shifts;
    return _shifts.where((s) {
      final name = (s['employeeName'] ?? '').toString().toLowerCase();
      final id = (s['employeeId'] ?? '').toString().toLowerCase();
      final stn = (s['stationName'] ?? '').toString().toLowerCase();
      final zone = (s['zone'] ?? '').toString().toLowerCase();
      return name.contains(q) || id.contains(q) || stn.contains(q) || zone.contains(q);
    }).toList();
  }

  String _formatDuration(int minutes) {
    if (minutes <= 0) return '—';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return '${h}h ${m}m';
  }

  void _exportCsv() {
    final rows = _filteredShifts;
    if (rows.isEmpty) return;
    final sb = StringBuffer();
    sb.writeln('Date,Employee ID,Employee Name,Station,Hub,Planned Shift,Shift In,Shift End,Duration,Late Mins,Early Out Mins,Status');
    for (final s in rows) {
      sb.writeln(
        '"${s['shiftDate'] ?? ''}","${s['employeeId'] ?? ''}","${s['employeeName'] ?? ''}","${s['stationName'] ?? ''}","${s['zone'] ?? ''}","${s['plannedShift'] ?? '12:00 PM - 10:00 PM IST'}","${s['checkInPretty'] ?? ''}","${s['checkOutPretty'] ?? ''}","${_formatDuration((s['durationMinutes'] as num?)?.toInt() ?? 0)}","${s['lateMinutes'] ?? 0}","${s['earlyOutMinutes'] ?? 0}","${s['status'] ?? ''}"',
      );
    }
    Clipboard.setData(ClipboardData(text: sb.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Shift Attendance CSV copied to clipboard!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isTamil = LanguageService().isTamil;
    final rows = _filteredShifts;
    final onTimeCount = rows.where((s) => s['isLate'] != true && s['checkInPretty'] != null).length;
    final lateCount = rows.where((s) => s['isLate'] == true).length;
    final alertCount = rows.where((s) => s['status'] == 'MISSED_CHECKOUT' || s['status'] == 'AUTO_GEOFENCE').length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.employeeName != null
              ? '${widget.employeeName} • ${isTamil ? "ஷிப்ட் நேரம்" : "Shift Timings"}'
              : (isTamil ? 'ஷிப்ட் வருகை & நேரம்' : 'Shift Attendance & Timings'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.event_note_rounded),
            tooltip: 'Holiday Calendar',
            onPressed: _showHolidaysSheet,
          ),
          IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip: 'Export CSV',
            onPressed: rows.isEmpty ? null : _exportCsv,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _loadShifts,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: context.softTint(AppColors.primary, lightAlpha: 0.08, darkAlpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 16, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isTamil
                              ? 'திட்டமிட்ட ஷிப்ட்: 12:00 PM – 10:00 PM IST (சலுகை: 12:15 PM வரை)'
                              : 'Planned Shift: 12:00 PM – 10:00 PM IST (Grace till 12:15 PM)',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: context.primaryText),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (widget.employeeId == null) ...[
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: isTamil ? 'பெயர், ஐடி, நிலையம் தேடுக...' : 'Search employee, ID, station, or hub...',
                      prefixIcon: const Icon(Icons.search, size: 19),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _rangeChip('TODAY', isTamil ? 'இன்று' : 'Today'),
                      const SizedBox(width: 6),
                      _rangeChip('7D', isTamil ? '7 நாட்கள்' : '7 Days'),
                      const SizedBox(width: 6),
                      _rangeChip('30D', isTamil ? '30 நாட்கள்' : '30 Days'),
                      const SizedBox(width: 6),
                      ActionChip(
                        avatar: const Icon(Icons.date_range_rounded, size: 15),
                        label: Text(
                          _rangePreset == 'CUSTOM'
                              ? '${_fmtDate(_startDate)} → ${_fmtDate(_endDate)}'
                              : (isTamil ? 'தேதி தேர்வு' : 'Custom'),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        onPressed: _pickCustomRange,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _kpiBadge('Total', '${rows.length}', Colors.indigo),
                    const SizedBox(width: 8),
                    _kpiBadge('On Time', '$onTimeCount', AppColors.success),
                    const SizedBox(width: 8),
                    _kpiBadge('Late In', '$lateCount', Colors.orange.shade700),
                    const SizedBox(width: 8),
                    _kpiBadge('Auto/Missed', '$alertCount', AppColors.error),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                    ? Center(
                        child: Text(
                          isTamil ? 'இந்த தேதியில் ஷிப்ட் பதிவுகள் இல்லை.' : 'No shift attendance records found for this period.',
                          style: TextStyle(color: context.secondaryText),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) => _buildShiftCard(rows[idx]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _rangeChip(String key, String label) {
    final selected = _rangePreset == key;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
      selected: selected,
      onSelected: (_) => _applyPreset(key),
    );
  }

  Widget _kpiBadge(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: color)),
            Text(label, style: TextStyle(fontSize: 10, color: context.secondaryText), overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  Widget _buildShiftCard(Map<String, dynamic> s) {
    final status = (s['status'] ?? 'ON_DUTY').toString();
    final isLate = s['isLate'] == true;
    final lateMins = (s['lateMinutes'] as num?)?.toInt() ?? 0;
    final isEarlyOut = s['isEarlyOut'] == true;
    final earlyMins = (s['earlyOutMinutes'] as num?)?.toInt() ?? 0;
    final durMins = (s['durationMinutes'] as num?)?.toInt() ?? 0;

    Color statusColor;
    String statusLabel;
    if (status == 'ON_DUTY') {
      statusColor = AppColors.success;
      statusLabel = 'ON DUTY';
    } else if (status == 'AUTO_GEOFENCE') {
      statusColor = Colors.deepPurple;
      statusLabel = 'AUTO END (>1 KM)';
    } else if (status == 'MISSED_CHECKOUT') {
      statusColor = AppColors.error;
      statusLabel = 'MISSED CHECK-OUT';
    } else if (status == 'HALF_DAY') {
      statusColor = Colors.amber.shade800;
      statusLabel = 'HALF DAY';
    } else if (status == 'ABSENT') {
      statusColor = AppColors.error;
      statusLabel = 'ABSENT';
    } else if (status == 'PRESENT') {
      statusColor = AppColors.success;
      statusLabel = 'PRESENT';
    } else {
      statusColor = Colors.blueGrey;
      statusLabel = status.isNotEmpty ? status : 'COMPLETED';
    }

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s['employeeName'] ?? ''} (${s['employeeId'] ?? ''})',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${s['stationName'] ?? ''} • ${s['zone'] ?? ''} Hub',
                        style: TextStyle(fontSize: 11.5, color: context.secondaryText),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 13, color: Colors.blueGrey),
                const SizedBox(width: 5),
                Text(
                  '${s['shiftDate'] ?? ''}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                if (s['hasSelfie'] == true) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.camera_front_rounded, size: 14, color: Colors.teal),
                ],
                if (s['geofenceDistanceM'] != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '${s['geofenceDistanceM']}m',
                    style: const TextStyle(fontSize: 10.5, color: Colors.teal, fontWeight: FontWeight.w600),
                  ),
                ],
                if (s['isHoliday'] == true) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.purple.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Holiday: ${s['holidayTitle'] ?? ''}',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.purple),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  'Duration: ${_formatDuration(durMins)}',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: context.primaryText),
                ),
              ],
            ),
            if ((s['correctionReason'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.indigo.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Corrected by ${s['correctedBy'] ?? 'Supervisor'}: ${s['correctionReason']}',
                  style: const TextStyle(fontSize: 11, color: Colors.indigo, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            if (tracker.currentHrmsRole != 'employee') ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.edit_calendar_rounded, size: 15),
                  label: const Text('Correct Attendance', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                  onPressed: () => _showCorrectionDialog(s),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: (isLate ? Colors.orange : AppColors.success).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Shift In', style: TextStyle(fontSize: 10, color: context.secondaryText)),
                        const SizedBox(height: 2),
                        Text(
                          (s['checkInPretty'] ?? '—').toString(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                        ),
                        if (s['checkInPretty'] != null)
                          Text(
                            isLate ? 'Late In (+${lateMins}m)' : 'On Time (≤12:15 PM)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isLate ? Colors.orange.shade800 : AppColors.success,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: (status == 'ON_DUTY' ? Colors.blue : Colors.blueGrey).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Shift End', style: TextStyle(fontSize: 10, color: context.secondaryText)),
                        const SizedBox(height: 2),
                        Text(
                          (s['checkOutPretty'] ?? (status == 'ON_DUTY' ? 'Active on Shift' : 'Not Recorded')).toString(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                        ),
                        if (s['checkOutPretty'] != null)
                          Text(
                            status == 'AUTO_GEOFENCE'
                                ? 'Auto End (>1 km)'
                                : (isEarlyOut ? 'Early Out (-${earlyMins}m)' : 'Full Shift (≥10:00 PM)'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: status == 'AUTO_GEOFENCE'
                                  ? Colors.deepPurple
                                  : (isEarlyOut ? Colors.orange.shade800 : AppColors.success),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showHolidaysSheet() async {
    List<Map<String, dynamic>> holidays = await ApiService.fetchHolidays();
    if (!mounted) return;
    final dateCtrl = TextEditingController(text: _fmtDate(DateTime.now()));
    final titleCtrl = TextEditingController();
    final canEdit = tracker.currentHrmsRole != 'employee' && tracker.currentHrmsRole != 'supervisor';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Holiday Calendar', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              if (canEdit) ...[
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: dateCtrl,
                        decoration: const InputDecoration(labelText: 'Date (YYYY-MM-DD)', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(labelText: 'Holiday Title', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        if (dateCtrl.text.trim().isEmpty || titleCtrl.text.trim().isEmpty) return;
                        final ok = await ApiService.saveHoliday(
                          holidayDate: dateCtrl.text.trim(),
                          title: titleCtrl.text.trim(),
                        );
                        if (ok) {
                          titleCtrl.clear();
                          holidays = await ApiService.fetchHolidays();
                          if (ctx.mounted) setSheetState(() {});
                          _loadShifts();
                        }
                      },
                      child: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              if (holidays.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No holidays configured yet.', textAlign: TextAlign.center),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: holidays.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final h = holidays[i];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.celebration_rounded, color: Colors.purple, size: 18),
                        title: Text(h['title']?.toString() ?? ''),
                        subtitle: Text('${h['holidayDate'] ?? ''} • ${h['stateName'] ?? 'ALL'}'),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCorrectionDialog(Map<String, dynamic> s) async {
    String newStatus = 'PRESENT';
    final inCtrl = TextEditingController(text: (s['checkInPretty'] ?? '').toString());
    final outCtrl = TextEditingController(text: (s['checkOutPretty'] ?? '').toString());
    final reasonCtrl = TextEditingController();
    String? err;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Manual Attendance Correction', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${s['employeeName'] ?? ''} • ${s['shiftDate'] ?? ''}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: newStatus,
                  decoration: const InputDecoration(labelText: 'Corrected Status', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'PRESENT', child: Text('PRESENT')),
                    DropdownMenuItem(value: 'HALF_DAY', child: Text('HALF_DAY')),
                    DropdownMenuItem(value: 'ABSENT', child: Text('ABSENT')),
                    DropdownMenuItem(value: 'COMPLETED', child: Text('COMPLETED')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlgState(() => newStatus = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: inCtrl,
                  decoration: const InputDecoration(labelText: 'Shift In (optional)', isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: outCtrl,
                  decoration: const InputDecoration(labelText: 'Shift Out (optional)', isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Reason (Mandatory) *', isDense: true),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (reasonCtrl.text.trim().isEmpty) {
                  setDlgState(() => err = 'Reason is required for audit trail.');
                  return;
                }
                final res = await ApiService.correctAttendance(
                  shiftDate: (s['shiftDate'] ?? '').toString(),
                  employeeId: (s['employeeId'] ?? '').toString(),
                  employeeName: (s['employeeName'] ?? '').toString(),
                  stationId: (s['stationId'] ?? '').toString(),
                  originalStatus: (s['status'] ?? '').toString(),
                  newStatus: newStatus,
                  correctedCheckIn: inCtrl.text.trim(),
                  correctedCheckOut: outCtrl.text.trim(),
                  reason: reasonCtrl.text.trim(),
                  correctedById: tracker.activeEmployeeId.isNotEmpty ? tracker.activeEmployeeId : 'ADMIN-01',
                  correctedByName: tracker.activeEmployeeName.isNotEmpty ? tracker.activeEmployeeName : 'Supervisor',
                );
                if (res['success'] == true) {
                  if (dCtx.mounted) Navigator.pop(dCtx, true);
                } else {
                  setDlgState(() => err = (res['error'] ?? 'Failed to save correction').toString());
                }
              },
              child: const Text('Save Correction'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      _loadShifts();
    }
  }
}
