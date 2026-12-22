import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/localization/language_service.dart';
import '../data/models/leave_and_activity_models.dart';
import '../data/services/tracker_service.dart';

Future<void> showLeaveManagementSheet(
  BuildContext context, {
  bool initialShowApprovals = false,
  bool defaultToday = false,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _LeaveManagementModal(
      initialShowApprovals: initialShowApprovals,
      defaultToday: defaultToday,
    ),
  );
}

class _LeaveManagementModal extends StatefulWidget {
  final bool initialShowApprovals;
  final bool defaultToday;
  const _LeaveManagementModal({
    required this.initialShowApprovals,
    this.defaultToday = false,
  });

  @override
  State<_LeaveManagementModal> createState() => _LeaveManagementModalState();
}

class _LeaveManagementModalState extends State<_LeaveManagementModal> {
  final tracker = TrackerService();
  final _reasonCtrl = TextEditingController();
  String _selectedType = 'Casual Leave';
  DateTime _startDate = DateTime.now().add(const Duration(days: 1));
  DateTime _endDate = DateTime.now().add(const Duration(days: 1));
  bool _submitting = false;
  bool _loading = true;
  String _approvalFilter = 'PENDING'; // PENDING | ALL

  // Active tab index:
  // Employee: 0 = Apply, 1 = My Leaves
  // Supervisor: 0 = Employee Approvals, 1 = Apply Leave, 2 = My Leaves
  // Admin/Manager: 0 = All Approvals
  int _tabIndex = 0;

  final List<String> _leaveTypes = [
    'Casual Leave',
    'Sick Leave',
    'Emergency Leave',
    'Earned Leave',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.defaultToday) {
      final now = DateTime.now();
      _startDate = now;
      _endDate = now;
      _selectedType = 'Sick Leave';
    }
    final role = tracker.currentHrmsRole;
    if (role == 'supervisor' && !widget.initialShowApprovals) {
      _tabIndex = 1;
    } else if (role == 'employee' && widget.initialShowApprovals) {
      _tabIndex = 1;
    }
    _loadLeaves();
  }

  Future<void> _loadLeaves() async {
    setState(() => _loading = true);
    if (tracker.currentHrmsRole == 'employee') {
      await tracker.refreshLeaves(employeeId: tracker.activeEmployeeId);
    } else {
      await tracker.refreshLeaves();
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  int get _daysCount {
    final diff = DateTime(_endDate.year, _endDate.month, _endDate.day)
        .difference(DateTime(_startDate.year, _startDate.month, _startDate.day))
        .inDays;
    return diff >= 0 ? diff + 1 : 1;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate.isBefore(_startDate)) _endDate = _startDate;
        } else {
          _endDate = picked.isBefore(_startDate) ? _startDate : picked;
        }
      });
    }
  }

  Future<void> _submitLeave() async {
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a reason for your leave.')),
      );
      return;
    }
    setState(() => _submitting = true);
    final res = await tracker.applyLeave(
      leaveType: _selectedType,
      startDate: _fmtDate(_startDate),
      endDate: _fmtDate(_endDate),
      totalDays: _daysCount,
      reason: reason,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res['success'] == true) {
      _reasonCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Leave request submitted successfully!'),
          backgroundColor: AppColors.success,
        ),
      );
      setState(() {
        _tabIndex = tracker.currentHrmsRole == 'supervisor' ? 2 : 1;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error']?.toString() ?? 'Could not submit leave request.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _handleReview(LeaveRequestRecord leave, String decision) async {
    final noteCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(decision == 'APPROVED' ? 'Approve Leave?' : 'Reject Leave?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${leave.employeeName} (${leave.employeeId}) • ${leave.totalDays} day(s)'),
            Text('${leave.startDate} to ${leave.endDate}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Review Note (Optional)',
                hintText: 'e.g. Approved, backup assigned',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx, false), child: Text(tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: decision == 'APPROVED' ? AppColors.success : AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dCtx, true),
            child: Text(decision == 'APPROVED' ? tr('approve') : tr('reject')),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final res = await tracker.reviewLeave(
      leaveId: leave.leaveId,
      status: decision,
      reviewNote: noteCtrl.text.trim(),
    );
    if (!mounted) return;
    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Leave marked as $decision.'),
          backgroundColor: decision == 'APPROVED' ? AppColors.success : Colors.orange.shade800,
        ),
      );
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error']?.toString() ?? 'Action blocked'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = tracker.currentHrmsRole;
    final isManagerOrAdmin = role == 'admin' || role == 'manager';
    final isSupervisor = role == 'supervisor';

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      builder: (_, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.event_note_rounded, color: AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('leave_management'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                        Text(
                          isManagerOrAdmin
                              ? 'Review Employee & Zonal Supervisor leaves'
                              : (isSupervisor
                                  ? 'Zone: ${tracker.currentHrmsZone} • Team Approvals & Own Leave'
                                  : 'Apply & track your leave requests'),
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: _loadLeaves,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            if (!isManagerOrAdmin)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    if (isSupervisor)
                      _tabPill(0, '${tr('leave_approvals')} (${tracker.pendingApprovalsCount})'),
                    if (isSupervisor) const SizedBox(width: 8),
                    _tabPill(isSupervisor ? 1 : 0, tr('apply_leave')),
                    const SizedBox(width: 8),
                    _tabPill(isSupervisor ? 2 : 1, tr('my_leaves')),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text('Pending (${tracker.pendingApprovalsCount})'),
                      selected: _approvalFilter == 'PENDING',
                      onSelected: (_) => setState(() => _approvalFilter = 'PENDING'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('All History'),
                      selected: _approvalFilter == 'ALL',
                      onSelected: (_) => setState(() => _approvalFilter = 'ALL'),
                    ),
                  ],
                ),
              ),
            const Divider(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildBody(scrollCtrl, isManagerOrAdmin, isSupervisor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabPill(int idx, String label) {
    final selected = _tabIndex == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tabIndex = idx),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(ScrollController scrollCtrl, bool isManagerOrAdmin, bool isSupervisor) {
    if (isManagerOrAdmin) {
      return _buildApprovalsList(scrollCtrl, forAdminOrManager: true);
    }
    if (isSupervisor) {
      if (_tabIndex == 0) return _buildApprovalsList(scrollCtrl, forAdminOrManager: false);
      if (_tabIndex == 1) return _buildApplyForm(scrollCtrl, isSupervisor: true);
      return _buildMyLeavesList(scrollCtrl);
    }
    if (_tabIndex == 0) return _buildApplyForm(scrollCtrl, isSupervisor: false);
    return _buildMyLeavesList(scrollCtrl);
  }

  Widget _buildApplyForm(ScrollController scrollCtrl, {required bool isSupervisor}) {
    return ListView(
      controller: scrollCtrl,
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.blue.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isSupervisor
                      ? 'Zonal Supervisor leave requests are routed directly to Managers & Admin for approval.'
                      : 'Your leave request goes to your Zonal Supervisor, Manager & Admin.',
                  style: TextStyle(fontSize: 12, color: Colors.blue.shade900),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _selectedType,
          decoration: InputDecoration(labelText: tr('leave_type')),
          items: _leaveTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) {
            if (v != null) setState(() => _selectedType = v);
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => _pickDate(isStart: true),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: tr('start_date'),
                    prefixIcon: const Icon(Icons.calendar_today, size: 18),
                  ),
                  child: Text(_fmtDate(_startDate), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: () => _pickDate(isStart: false),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: tr('end_date'),
                    prefixIcon: const Icon(Icons.event, size: 18),
                  ),
                  child: Text(_fmtDate(_endDate), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.teal.shade200),
            ),
            child: Text(
              'Total Requested: $_daysCount ${_daysCount == 1 ? 'Day' : 'Days'}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal.shade800),
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _reasonCtrl,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: tr('leave_reason'),
            hintText: 'Mention reason or alternate coverage plan...',
          ),
        ),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 48),
          ),
          icon: _submitting
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send_rounded),
          label: Text(tr('submit_leave')),
          onPressed: _submitting ? null : _submitLeave,
        ),
      ],
    );
  }

  Widget _buildMyLeavesList(ScrollController scrollCtrl) {
    final mine = tracker.leaveRequests.where((l) => l.employeeId == tracker.activeEmployeeId).toList();
    if (mine.isEmpty) {
      return const Center(child: Text('No leave applications submitted yet.', style: TextStyle(color: AppColors.textSecondary)));
    }
    return ListView.separated(
      controller: scrollCtrl,
      padding: const EdgeInsets.all(16),
      itemCount: mine.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _leaveCard(mine[i], canReview: false),
    );
  }

  Widget _buildApprovalsList(ScrollController scrollCtrl, {required bool forAdminOrManager}) {
    final list = tracker.visibleLeaveRequests.where((l) {
      if (!forAdminOrManager) {
        // Supervisors see ONLY Employee (field operator) requests
        if (l.role.toLowerCase() != 'employee') return false;
      }
      if (forAdminOrManager && _approvalFilter == 'PENDING') {
        return l.status == 'PENDING';
      }
      return true;
    }).toList();

    if (list.isEmpty) {
      return Center(
        child: Text(
          forAdminOrManager
              ? 'No ${_approvalFilter == 'PENDING' ? 'pending ' : ''}leave requests found.'
              : 'No Employee leave requests in ${tracker.currentHrmsZone} Zone.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.separated(
      controller: scrollCtrl,
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final l = list[i];
        final canReview = l.status == 'PENDING' &&
            l.employeeId != tracker.activeEmployeeId &&
            (forAdminOrManager || l.role.toLowerCase() == 'employee');
        return _leaveCard(l, canReview: canReview);
      },
    );
  }

  Widget _leaveCard(LeaveRequestRecord l, {required bool canReview}) {
    final isSup = l.role.toLowerCase() == 'supervisor';
    Color statusColor = Colors.orange.shade800;
    Color statusBg = Colors.orange.shade50;
    if (l.status == 'APPROVED') {
      statusColor = AppColors.success;
      statusBg = Colors.green.shade50;
    } else if (l.status == 'REJECTED') {
      statusColor = AppColors.error;
      statusBg = Colors.red.shade50;
    }

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isSup ? Colors.purple.shade200 : Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${l.employeeName} (${l.employeeId})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isSup ? Colors.purple.shade50 : Colors.teal.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isSup ? 'Zonal Supervisor' : 'Field Operator',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isSup ? Colors.purple.shade800 : Colors.teal.shade800),
                            ),
                          ),
                          if (l.zone.isNotEmpty && l.zone != 'Unassigned')
                            Text('${l.zone} Zone', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          if (l.stationName.isNotEmpty)
                            Text('• ${l.stationName}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(8)),
                  child: Text(l.status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor)),
                ),
              ],
            ),
            const Divider(height: 14),
            Text('${l.leaveType}: ${l.startDate} → ${l.endDate} (${l.totalDays} day${l.totalDays == 1 ? '' : 's'})',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
            const SizedBox(height: 4),
            Text(l.reason, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (l.reviewedByName != null && l.reviewedByName!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Reviewed by ${l.reviewedByName}${l.reviewNote != null && l.reviewNote!.isNotEmpty ? ': "${l.reviewNote}"' : ''}',
                style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: statusColor),
              ),
            ],
            if (canReview) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error)),
                      icon: const Icon(Icons.close, size: 16),
                      label: Text(tr('reject')),
                      onPressed: () => _handleReview(l, 'REJECTED'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
                      icon: const Icon(Icons.check, size: 16),
                      label: Text(tr('approve')),
                      onPressed: () => _handleReview(l, 'APPROVED'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
