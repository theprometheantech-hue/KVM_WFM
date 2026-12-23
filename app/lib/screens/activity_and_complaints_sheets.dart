import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_colors.dart';
import '../core/localization/language_service.dart';
import '../data/models/leave_and_activity_models.dart';
import '../data/services/tracker_service.dart';

Future<void> showActivityCenterSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _ActivityCenterModal(),
  );
}

class _ActivityCenterModal extends StatefulWidget {
  const _ActivityCenterModal();

  @override
  State<_ActivityCenterModal> createState() => _ActivityCenterModalState();
}

class _ActivityCenterModalState extends State<_ActivityCenterModal> {
  final tracker = TrackerService();
  String _filter = 'ALL'; // ALL | ALERTS | STAFF | SUPERVISORS | LEAVE_COMPLAINT
  bool _refreshing = false;

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await tracker.refreshActivityNotifications();
    if (mounted) setState(() => _refreshing = false);
  }

  List<ActivityNotificationRecord> _filtered() {
    final all = tracker.visibleActivityNotifications;
    switch (_filter) {
      case 'ALERTS':
        return all.where((n) => n.severity == 'ALERT' || n.severity == 'WARN' || n.category == 'FAULT').toList();
      case 'STAFF':
        return all.where((n) => n.actorRole.toLowerCase() == 'employee').toList();
      case 'SUPERVISORS':
        return all.where((n) => n.actorRole.toLowerCase() == 'supervisor').toList();
      case 'LEAVE_COMPLAINT':
        return all.where((n) => n.category == 'LEAVE' || n.category == 'COMPLAINT' || n.category == 'FEEDBACK').toList();
      default:
        return all;
    }
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'FAULT':
        return Icons.warning_amber_rounded;
      case 'LEAVE':
        return Icons.event_busy_rounded;
      case 'COMPLAINT':
      case 'FEEDBACK':
        return Icons.support_agent_rounded;
      case 'GPS_PING':
        return Icons.gps_fixed_rounded;
      case 'AUTH':
        return Icons.verified_user_rounded;
      default:
        return Icons.access_time_filled_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered();
    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      builder: (_, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: context.softTint(Colors.indigo), borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.notifications_active_rounded, color: context.isDark ? const Color(0xFFA5B4FC) : Colors.indigo.shade700),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('activity_center'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                        Text(
                          tracker.isSupervisorRestricted
                              ? '${tracker.currentHrmsZone} Zone live log (${items.length})'
                              : 'All Employees & Zonal Supervisors (${items.length})',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: _refreshing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh),
                    onPressed: _refreshing ? null : _refresh,
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  _chip('ALL', tr('notif_all')),
                  _chip('ALERTS', tr('notif_alerts')),
                  _chip('STAFF', tr('notif_staff')),
                  if (!tracker.isSupervisorRestricted) _chip('SUPERVISORS', tr('notif_supervisors')),
                  _chip('LEAVE_COMPLAINT', tr('notif_leave_complaints')),
                ],
              ),
            ),
            const Divider(height: 12),
            Expanded(
              child: items.isEmpty
                  ? const Center(
                      child: Text('No recorded activities yet for this filter.', style: TextStyle(color: AppColors.textSecondary)),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final n = items[i];
                        final isSup = n.actorRole.toLowerCase() == 'supervisor';
                        Color accent = Colors.blue.shade700;
                        if (n.severity == 'ALERT') accent = AppColors.error;
                        if (n.severity == 'WARN') accent = Colors.orange.shade800;

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: n.severity == 'ALERT' ? context.softTint(AppColors.error, lightAlpha: 0.08, darkAlpha: 0.18) : context.cardBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: accent.withOpacity(0.30)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: accent.withOpacity(0.14),
                                child: Icon(_categoryIcon(n.category), size: 17, color: accent),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(n.title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: context.primaryText)),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: context.softTint(isSup ? Colors.purple : Colors.teal),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            n.actorRole,
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold,
                                              color: isSup ? (context.isDark ? const Color(0xFFD8B4FE) : Colors.purple.shade800) : (context.isDark ? Colors.tealAccent.shade200 : Colors.teal.shade800),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(n.message, style: TextStyle(fontSize: 12, color: context.primaryText)),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '${n.actorName} (${n.actorId}) • ${n.zone}',
                                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                                        ),
                                        Text(n.createdAt, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                        if (n.latitude != null && n.longitude != null)
                                          InkWell(
                                            onTap: () async {
                                              final uri = Uri.parse(
                                                'https://www.google.com/maps/search/?api=1&query=${n.latitude},${n.longitude}',
                                              );
                                              if (await canLaunchUrl(uri)) {
                                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                                              }
                                            },
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.map, size: 12, color: Colors.blue.shade700),
                                                const SizedBox(width: 2),
                                                Text(
                                                  tr('view_on_maps'),
                                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blue.shade700),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String key, String label) {
    final selected = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: selected ? Colors.white : context.primaryText)),
        selected: selected,
        selectedColor: context.brandAccent,
        backgroundColor: context.surfaceVariantBg,
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }
}

Future<void> showCustomerComplaintsBoardSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _ComplaintsBoardModal(),
  );
}

class _ComplaintsBoardModal extends StatefulWidget {
  const _ComplaintsBoardModal();

  @override
  State<_ComplaintsBoardModal> createState() => _ComplaintsBoardModalState();
}

class _ComplaintsBoardModalState extends State<_ComplaintsBoardModal> {
  final tracker = TrackerService();
  String _statusFilter = 'OPEN'; // OPEN | RESOLVED | ALL
  bool _refreshing = false;

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await tracker.refreshFeedbacks();
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _resolve(CustomerFeedbackRecord item) async {
    final noteCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Resolve Customer Report'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${item.stationName} (${item.machineCode}) • ${item.category}'),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Action Taken / Resolution Note',
                hintText: 'e.g. Sensor cleaned, customer payout credited',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx, false), child: Text(tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dCtx, true),
            child: Text(tr('mark_resolved')),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final ok = await tracker.resolveCustomerFeedback(
      feedbackId: item.feedbackId,
      resolutionNote: noteCtrl.text.trim(),
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report marked as Resolved.'), backgroundColor: AppColors.success),
      );
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = tracker.visibleCustomerFeedbacks.where((f) {
      if (_statusFilter == 'ALL') return true;
      return f.status == _statusFilter;
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      builder: (_, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: context.softTint(Colors.deepOrange), borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.support_agent_rounded, color: Colors.deepOrange.shade700),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Customer Feedback & Complaints', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                        Text(
                          'Open Complaints: ${tracker.openComplaintsCount} • Total Records: ${tracker.visibleCustomerFeedbacks.length}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: _refreshing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh),
                    onPressed: _refreshing ? null : _refresh,
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  ChoiceChip(label: const Text('Open'), selected: _statusFilter == 'OPEN', onSelected: (_) => setState(() => _statusFilter = 'OPEN')),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('Resolved'), selected: _statusFilter == 'RESOLVED', onSelected: (_) => setState(() => _statusFilter = 'RESOLVED')),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('All'), selected: _statusFilter == 'ALL', onSelected: (_) => setState(() => _statusFilter = 'ALL')),
                ],
              ),
            ),
            const Divider(height: 12),
            Expanded(
              child: items.isEmpty
                  ? const Center(child: Text('No customer feedback or complaints in this filter.', style: TextStyle(color: AppColors.textSecondary)))
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final f = items[i];
                        final isComplaint = f.feedbackType == 'COMPLAINT';
                        Color sevColor = Colors.teal.shade700;
                        if (f.severity == 'HIGH') sevColor = AppColors.error;
                        if (f.severity == 'MEDIUM') sevColor = Colors.orange.shade800;

                        return Card(
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: isComplaint && f.status == 'OPEN' ? Colors.red.shade200 : Colors.grey.shade200),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: isComplaint ? Colors.red.shade50 : Colors.green.shade50,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${f.feedbackType} • ${f.severity}',
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isComplaint ? sevColor : AppColors.success),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(f.category, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: f.status == 'OPEN' ? Colors.orange.shade50 : Colors.green.shade50,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        f.status,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: f.status == 'OPEN' ? Colors.orange.shade900 : AppColors.success,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text('${f.stationName} (${f.machineCode}) • ${f.zone} Zone', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 4),
                                Text(f.notes, style: const TextStyle(fontSize: 12.5)),
                                if (f.customerName.isNotEmpty || f.customerMobile.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Customer: ${f.customerName.isNotEmpty ? f.customerName : 'Anonymous'}${f.customerMobile.isNotEmpty ? ' • ${f.customerMobile}' : ''}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                ],
                                const SizedBox(height: 4),
                                Text(
                                  'Reported by: ${f.employeeName} (${f.employeeId}) • ${f.createdAt}',
                                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                                ),
                                if (f.status == 'RESOLVED' && f.resolvedBy != null && f.resolvedBy!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Resolved by ${f.resolvedBy}${f.resolutionNote != null && f.resolutionNote!.isNotEmpty ? ': "${f.resolutionNote}"' : ''}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.success, fontStyle: FontStyle.italic),
                                  ),
                                ],
                                if (f.status == 'OPEN') ...[
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      icon: const Icon(Icons.task_alt, size: 16),
                                      label: Text(tr('mark_resolved')),
                                      onPressed: () => _resolve(f),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
