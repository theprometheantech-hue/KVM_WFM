import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_service.dart';
import '../../core/localization/language_service.dart';
import '../../core/utils/app_helpers.dart';
import '../../core/widgets/cinematic_ui.dart';
import '../../data/models/onboarding_model.dart';
import '../../data/models/duty_log_model.dart';
import '../../data/services/tracker_service.dart';
import '../../data/services/api_service.dart';
import 'gate_pass_history_screen.dart';
import 'admin_staff_management_screen.dart';
import 'live_route_tracking_screen.dart';
import 'cash_reconciliation_screen.dart';
import 'location_details_modal.dart';
import 'credentials_success_dialog.dart';
import 'add_employee_sheet.dart';
import 'leave_management_sheet.dart';
import 'activity_and_complaints_sheets.dart';
import 'manage_hubs_sheet.dart';
import 'edit_staff_sheet.dart';
import 'login_screen.dart';
import 'shift_attendance_screen.dart';

class SupervisorMonitorScreen extends StatefulWidget {
  const SupervisorMonitorScreen({super.key});

  @override
  State<SupervisorMonitorScreen> createState() => _SupervisorMonitorScreenState();
}

class _SupervisorMonitorScreenState extends State<SupervisorMonitorScreen> {
  final tracker = TrackerService();
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _filter = 'All';
  String _selectedState = 'All';
  String _selectedDistrict = 'All';
  String _selectedZone = 'All';
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    tracker.addListener(_refreshState);
    LanguageService().addListener(_refreshState);
    tracker.syncWithCloud();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      tracker.syncWithCloud();
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    tracker.removeListener(_refreshState);
    LanguageService().removeListener(_refreshState);
    super.dispose();
  }

  void _refreshState() {
    if (mounted) setState(() {});
  }

  void _showAddEmployeeModal({String? preselectedStationId}) {
    showAddEmployeeSheet(
      context: context,
      tracker: tracker,
      preselectedStationId: preselectedStationId,
      onCreated: (createdEmp) {
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Employee ${createdEmp.fullName} (${createdEmp.employeeId}) provisioned!'),
            backgroundColor: Colors.green,
          ),
        );
        _showCredentialsModal(createdEmp);
      },
    );
  }

  void _showLeadershipLoginLogsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        String roleFilter = 'all'; // all | employee | leadership | admin
        String search = '';
        List<Map<String, dynamic>>? logs;
        bool isLoading = true;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            if (isLoading && logs == null) {
              ApiService.fetchLoginLogs(
                role: roleFilter == 'all' ? null : roleFilter,
                zone: tracker.isSupervisorRestricted ? tracker.currentHrmsZone : null,
              ).then((res) {
                if (ctx.mounted) {
                  setModalState(() {
                    logs = res ?? [];
                    isLoading = false;
                  });
                }
              });
            }
            final q = search.trim().toLowerCase();
            final filteredLogs = (logs ?? []).where((l) {
              if (q.isEmpty) return true;
              final name = (l['fullName'] ?? '').toString().toLowerCase();
              final id = (l['employeeId'] ?? '').toString().toLowerCase();
              final zone = (l['zone'] ?? '').toString().toLowerCase();
              final stn = (l['stationName'] ?? '').toString().toLowerCase();
              return name.contains(q) || id.contains(q) || zone.contains(q) || stn.contains(q);
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.78,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.login_rounded, color: AppColors.primary),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Staff Login Time Tracker',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        onPressed: () {
                          setModalState(() {
                            isLoading = true;
                            logs = null;
                          });
                        },
                      ),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search name, ID, hub, or station...',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    ),
                    onChanged: (v) => setModalState(() => search = v),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final item in [
                          ('all', 'All Staff'),
                          ('employee', 'Employees'),
                          ('leadership', 'Supervisors & Managers'),
                          ('admin', 'Admin'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(item.$2, style: const TextStyle(fontSize: 11)),
                              selected: roleFilter == item.$1,
                              onSelected: (_) {
                                setModalState(() {
                                  roleFilter = item.$1;
                                  isLoading = true;
                                  logs = null;
                                });
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 16),
                  if (isLoading)
                    const Expanded(child: Center(child: CircularProgressIndicator()))
                  else if (filteredLogs.isEmpty)
                    const Expanded(child: Center(child: Text('No login logs recorded yet.', style: TextStyle(color: Colors.grey))))
                  else
                    Expanded(
                      child: ListView.separated(
                        itemCount: filteredLogs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final l = filteredLogs[idx];
                          final roleStr = (l['role'] ?? 'employee').toString();
                          final fullName = (l['fullName'] ?? '').toString();
                          final empId = (l['employeeId'] ?? '').toString();
                          final zoneStr = (l['zone'] ?? 'ALL').toString();
                          final stnStr = (l['stationName'] ?? '').toString();
                          final loginTimeStr = (l['loginTime'] ?? '').toString();
                          final isEmp = roleStr.toLowerCase() == 'employee';
                          return Card(
                            elevation: 1,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: Colors.grey.shade200),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: isEmp ? Colors.teal.shade50 : Colors.indigo.shade50,
                                    child: Text(
                                      roleStr.isNotEmpty ? roleStr.substring(0, 1).toUpperCase() : 'S',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: isEmp ? Colors.teal : Colors.indigo,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '$fullName ($empId)',
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: isEmp ? Colors.teal.shade50 : Colors.indigo.shade50,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                roleStr.toUpperCase(),
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: isEmp ? Colors.teal.shade800 : Colors.indigo.shade800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          stnStr.isNotEmpty ? '$stnStr • $zoneStr Hub' : 'Hub: $zoneStr',
                                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                        ),
                                        const SizedBox(height: 5),
                                        Row(
                                          children: [
                                            const Icon(Icons.access_time_filled, size: 13, color: AppColors.primary),
                                            const SizedBox(width: 5),
                                            Expanded(
                                              child: Text(
                                                loginTimeStr,
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showEditStationModal(StationDutyLog stn) {
    final nameCtrl = TextEditingController(text: stn.stationName);
    final codeCtrl = TextEditingController(text: stn.machineCode);
    final addressCtrl = TextEditingController(text: stn.address ?? '');
    String selectedWorkerId = stn.employeeId;
    final hubOptions = <String>{...tracker.hubNames, if (stn.zone.isNotEmpty) stn.zone}.toList();
    String selectedZone = hubOptions.contains(stn.zone) ? stn.zone : hubOptions.first;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 16,
            left: 20,
            right: 20,
            top: 12,
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top drag pill
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.edit_location_alt, color: Colors.teal.shade700, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Edit Location',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        Text(
                          '${stn.stationName} • ID: ${stn.stationId}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Update location name, machine code, physical address, or reassign operator.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: nameCtrl,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'Location / Station Name *',
                          hintText: 'e.g. Arani Central Hub',
                          prefixIcon: const Icon(Icons.location_on_outlined, color: Colors.teal),
                          filled: true,
                          fillColor: Colors.teal.shade50.withOpacity(0.35),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: codeCtrl,
                        decoration: InputDecoration(
                          labelText: 'Machine Hardware Code *',
                          hintText: 'e.g. MCH-ARN-01',
                          prefixIcon: const Icon(Icons.qr_code_2),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: addressCtrl,
                        decoration: InputDecoration(
                          labelText: 'Landmark / Area Physical Address',
                          hintText: 'e.g. Opposite Old Bus Stand Platform 2',
                          prefixIcon: const Icon(Icons.pin_drop_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!tracker.isSupervisorRestricted)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            icon: const Icon(Icons.tune_rounded, size: 14),
                            label: Text(tr('manage_hubs'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                            onPressed: isSaving
                                ? null
                                : () async {
                                    await showManageHubsSheet(context);
                                    setModalState(() {});
                                  },
                          ),
                        ),
                      DropdownButtonFormField<String>(
                        value: selectedZone,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: tr('hub_area_label'),
                          prefixIcon: const Icon(Icons.hub_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                        items: (<String>{...tracker.hubNames, selectedZone}.toList())
                            .map((z) => DropdownMenuItem(value: z, child: Text(z)))
                            .toList(),
                        onChanged: isSaving ? null : (val) {
                          if (val != null) setModalState(() => selectedZone = val);
                        },
                      ),
                      const SizedBox(height: 14),
                      const Text('Assigned Operator', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Builder(builder: (_) {
                          final fieldOps = tracker.registeredEmployees
                              .where((e) =>
                                  e.employeeId != 'ADMIN-01' &&
                                  e.role == 'employee' &&
                                  !e.employeeId.toUpperCase().startsWith('SUP-') &&
                                  !e.employeeId.toUpperCase().startsWith('MGR-'))
                              .toList();
                          return DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: fieldOps.any((e) => e.employeeId == selectedWorkerId) ? selectedWorkerId : '',
                              isExpanded: true,
                              items: [
                                const DropdownMenuItem<String>(
                                  value: '',
                                  child: Text('Unassigned (Vacant)', style: TextStyle(color: Colors.grey)),
                                ),
                                ...fieldOps.map((emp) {
                                  return DropdownMenuItem<String>(
                                    value: emp.employeeId,
                                    child: Text('${emp.fullName} (${emp.employeeId})'),
                                  );
                                }),
                              ],
                              onChanged: isSaving ? null : (val) {
                                if (val != null) {
                                  setModalState(() => selectedWorkerId = val);
                                }
                              },
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 20),

                      // Primary Save Button (Full Width, prominent, with loading spinner)
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check_circle_outline, size: 20),
                          label: Text(
                            isSaving ? 'Saving Changes...' : 'Save Changes',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          onPressed: isSaving ? null : () async {
                            final newName = nameCtrl.text.trim();
                            final newCode = codeCtrl.text.trim();
                            final newAddress = addressCtrl.text.trim();

                            if (newName.isEmpty || newCode.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Machine Code and Station Name cannot be empty.')),
                              );
                              return;
                            }

                            setModalState(() => isSaving = true);

                            String workerName = 'Unassigned';
                            if (selectedWorkerId.isNotEmpty) {
                              final found = tracker.registeredEmployees.where((e) => e.employeeId == selectedWorkerId);
                              if (found.isNotEmpty) workerName = found.first.fullName;
                            }

                            await tracker.updateStationDetails(
                              stationId: stn.stationId,
                              stationName: newName,
                              machineCode: newCode,
                              address: newAddress,
                              zone: selectedZone,
                              employeeId: selectedWorkerId,
                              employeeName: workerName,
                            );

                            // Update registered employees mapping
                            for (int i = 0; i < tracker.registeredEmployees.length; i++) {
                              final emp = tracker.registeredEmployees[i];
                              if (emp.employeeId == selectedWorkerId) {
                                tracker.registeredEmployees[i] = emp.copyWith(
                                  assignedStationId: stn.stationId,
                                  assignedStationName: newName,
                                );
                              } else if (emp.assignedStationId == stn.stationId && emp.employeeId != selectedWorkerId) {
                                tracker.registeredEmployees[i] = emp.copyWith(
                                  assignedStationId: null,
                                  assignedStationName: 'Unassigned',
                                );
                              }
                            }

                            await tracker.syncWithCloud();
                            if (mounted) setState(() {});

                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Station ${stn.stationId} saved as "$newName" successfully!'),
                                backgroundColor: Colors.teal.shade800,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Secondary Actions Row: Delete Station & Cancel
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (!tracker.isSupervisorRestricted)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.red.shade700,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                              label: const Text(
                                'Delete Station',
                                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              onPressed: isSaving ? null : () {
                                Navigator.pop(ctx);
                                _confirmDeleteStation(stn);
                              },
                            )
                          else
                            const SizedBox.shrink(),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            ),
                            onPressed: isSaving ? null : () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReassignStationStaffModal(StationDutyLog stn) {
    String selectedWorkerId = stn.employeeId;
    final staff = tracker.registeredEmployees
        .where((e) =>
            e.employeeId != 'ADMIN-01' &&
            e.role == 'employee' &&
            !e.employeeId.toUpperCase().startsWith('SUP-') &&
            !e.employeeId.toUpperCase().startsWith('MGR-'))
        .toList();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 16,
            left: 20,
            right: 20,
            top: 12,
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top drag pill
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.swap_horiz, color: Colors.indigo.shade700, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('reassign_staff'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        Text('${stn.stationName} • ID: ${stn.stationId}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Select an existing registered staff operator or provision a new staff member for this station:',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      const Text('Choose Assigned Staff Operator *', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: staff.any((e) => e.employeeId == selectedWorkerId) ? selectedWorkerId : '',
                            isExpanded: true,
                            items: [
                              const DropdownMenuItem<String>(
                                value: '',
                                child: Text('Unassigned (Vacant)', style: TextStyle(color: Colors.grey)),
                              ),
                              ...staff.map((emp) {
                                return DropdownMenuItem<String>(
                                  value: emp.employeeId,
                                  child: Text('${emp.fullName} (🪪 ${emp.employeeId})'),
                                );
                              }),
                            ],
                            onChanged: isSaving ? null : (val) {
                              if (val != null) {
                                setModalState(() => selectedWorkerId = val);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.person_add, size: 18),
                        label: const Text('+ Provision New Staff Member', style: TextStyle(fontWeight: FontWeight.w600)),
                        onPressed: isSaving ? null : () {
                          Navigator.pop(ctx);
                          _showAddEmployeeModal(preselectedStationId: stn.stationId);
                        },
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check_circle_outline, size: 20),
                          label: Text(
                            isSaving ? 'Saving Assignment...' : 'Save Assignment',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          onPressed: isSaving ? null : () async {
                            setModalState(() => isSaving = true);
                            String workerName = 'Unassigned';
                            if (selectedWorkerId.isNotEmpty) {
                              final found = staff.where((e) => e.employeeId == selectedWorkerId);
                              if (found.isNotEmpty) workerName = found.first.fullName;
                            }

                            await tracker.updateStationDetails(
                              stationId: stn.stationId,
                              stationName: stn.stationName,
                              machineCode: stn.machineCode,
                              address: stn.address,
                              employeeId: selectedWorkerId,
                              employeeName: workerName,
                            );

                            for (int i = 0; i < tracker.registeredEmployees.length; i++) {
                              final emp = tracker.registeredEmployees[i];
                              if (emp.employeeId == selectedWorkerId) {
                                tracker.registeredEmployees[i] = emp.copyWith(
                                  assignedStationId: stn.stationId,
                                  assignedStationName: stn.stationName,
                                );
                              } else if (emp.assignedStationId == stn.stationId && emp.employeeId != selectedWorkerId) {
                                tracker.registeredEmployees[i] = emp.copyWith(
                                  assignedStationId: null,
                                  assignedStationName: 'Unassigned',
                                );
                              }
                            }

                            await tracker.syncWithCloud();
                            if (mounted) setState(() {});
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Staff for "${stn.stationName}" updated to $workerName!'),
                                backgroundColor: Colors.teal.shade800,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          onPressed: isSaving ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancel', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCredentialsModal(RegisteredEmployee emp) {
    CredentialsSuccessDialog.show(context, emp);
  }

  void _showAllLocationsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final stns = tracker.stations;
            return Container(
              height: MediaQuery.of(context).size.height * 0.82,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.location_on, color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${tr('locations')} (${stns.length} Total)',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Manage fleet stations: Add, edit names, or delete units.',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (btnCtx, constraints) {
                      final addLocBtn = OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.teal.shade800,
                          side: BorderSide(color: Colors.teal.shade400),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        ),
                        icon: const Icon(Icons.add_location_alt, size: 16),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(tr('add_location'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _showAddLocationModal();
                        },
                      );
                      final addEmpBtn = ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        ),
                        icon: const Icon(Icons.person_add, size: 16),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(tr('add_employee'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _showAddEmployeeModal();
                        },
                      );
                      if (constraints.maxWidth < 520) {
                        return Row(
                          children: [
                            Expanded(child: addLocBtn),
                            const SizedBox(width: 10),
                            Expanded(child: addEmpBtn),
                          ],
                        );
                      }
                      return Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [addLocBtn, addEmpBtn],
                      );
                    },
                  ),
                  const Divider(height: 20),
                  Expanded(
                    child: ListView.separated(
                      itemCount: stns.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final s = stns[idx];
                        final isVacant = s.employeeName == 'Unassigned' || s.employeeName.isEmpty;
                        return Card(
                          elevation: 1.5,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: Colors.grey.shade200),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 16,
                                      backgroundColor: Colors.teal.shade50,
                                      child: Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal.shade800, fontSize: 11)),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(s.stationName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15), overflow: TextOverflow.ellipsis),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: s.isPresent ? Colors.green.shade50 : Colors.red.shade50,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        s.isPresent ? tr('staff_present') : tr('unattended'),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: s.isPresent ? Colors.green.shade800 : Colors.red.shade800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'ID: ${s.stationId} • Machine: ${s.machineCode} • Worker: ${isVacant ? tr('unassigned_vacant') : s.employeeName}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                                if (s.address != null && s.address!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Address: ${s.address}',
                                    style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade700),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.teal.shade800,
                                          side: BorderSide(color: Colors.teal.shade300),
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: const Size(0, 32),
                                        ),
                                        icon: const Icon(Icons.edit_note, size: 16),
                                        label: Text(tr('edit_rename'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          _showEditStationModal(s);
                                        },
                                      ),
                                    ),
                                    if (!tracker.isSupervisorRestricted) ...[
                                      const SizedBox(width: 8),
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          foregroundColor: Colors.red.shade700,
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: const Size(0, 32),
                                        ),
                                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 16),
                                        label: Text(tr('delete_station'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red)),
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          _confirmDeleteStation(s);
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showAddLocationModal() {
    final locationNameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final hubOptions = tracker.hubNames;
    String selectedZone = (tracker.isSupervisorRestricted && tracker.currentHrmsZone != 'ALL')
        ? tracker.currentHrmsZone
        : hubOptions.first;
    String? modalError;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 16,
            left: 20,
            right: 20,
            top: 12,
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.add_location_alt, color: Colors.teal.shade700, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Add New Location', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        Text('Add a new operational vending station', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Create a new operational vending station. It will instantly appear on your fleet grid.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: locationNameCtrl,
                        autofocus: true,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'Location / Station Name *',
                          hintText: 'e.g. Vellore Bus Terminus Hub',
                          prefixIcon: const Icon(Icons.location_on_outlined, color: Colors.teal),
                          filled: true,
                          fillColor: Colors.teal.shade50.withOpacity(0.35),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: codeCtrl,
                        decoration: InputDecoration(
                          labelText: 'Station / Machine Code (Optional)',
                          hintText: 'e.g. MCH-VEL-01 (Auto-generated if empty)',
                          prefixIcon: const Icon(Icons.qr_code),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!tracker.isSupervisorRestricted)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            icon: const Icon(Icons.tune_rounded, size: 14),
                            label: Text(tr('manage_hubs'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                            onPressed: isSaving
                                ? null
                                : () async {
                                    await showManageHubsSheet(context);
                                    setModalState(() {});
                                  },
                          ),
                        ),
                      DropdownButtonFormField<String>(
                        value: (<String>{...tracker.hubNames, selectedZone}.contains(selectedZone))
                            ? selectedZone
                            : tracker.hubNames.first,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: tr('hub_area_label'),
                          prefixIcon: const Icon(Icons.hub_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                        items: (<String>{...tracker.hubNames, selectedZone}.toList())
                            .map((z) => DropdownMenuItem(value: z, child: Text(z)))
                            .toList(),
                        onChanged: isSaving ? null : (val) {
                          if (val != null) setModalState(() => selectedZone = val);
                        },
                      ),
                      if (modalError != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade300),
                          ),
                          child: Text(modalError!, style: TextStyle(color: Colors.red.shade900, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check, size: 20),
                          label: Text(
                            isSaving ? 'Adding Station...' : 'Add Station',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          onPressed: isSaving ? null : () async {
                            final locName = locationNameCtrl.text.trim();
                            if (!isValidStationName(locName)) {
                              setModalState(() => modalError = 'Station name must include letters (e.g. Arani Hub), not numbers only.');
                              return;
                            }

                            setModalState(() {
                              modalError = null;
                              isSaving = true;
                            });

                            final newStation = tracker.addNewStationLocation(
                              locationName: locName,
                              machineCode: codeCtrl.text.trim().isNotEmpty ? codeCtrl.text.trim() : null,
                              zone: selectedZone,
                            );

                            await ApiService.addStationLocation(
                              locationName: newStation.stationName,
                              machineCode: newStation.machineCode,
                              zone: selectedZone,
                            );

                            await tracker.syncWithCloud();
                            if (mounted) setState(() {});
                            Navigator.pop(ctx);

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Station "${newStation.stationName}" added to fleet!'),
                                backgroundColor: Colors.teal.shade800,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          onPressed: isSaving ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancel', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showStaffOnDutyModal() {
    final onDutyStations = tracker.stations.where((s) => s.isPresent).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            left: 20,
            right: 20,
            top: 12,
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag pill
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.badge, color: Colors.green.shade700, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Staff On Duty (${onDutyStations.length} Active)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        const Text(
                          'Real-time personnel attendance & shift performance',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 20),
              if (onDutyStations.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.person_off_outlined, size: 54, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'No staff currently on shift.',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Personnel check-ins will appear live here automatically.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.badge_outlined, size: 16),
                          label: const Text('View All Staff Directory'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _showStaffRosterSheet();
                          },
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: onDutyStations.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      final stn = onDutyStations[idx];
                      final isUnassigned = stn.employeeName == 'Unassigned' || stn.employeeName.isEmpty;
                      final workerName = isUnassigned ? 'Field Operator' : stn.employeeName;

                      return Card(
                        elevation: 1.5,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.green.shade100),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: Colors.green.shade50,
                                    child: Text(
                                      workerName.isNotEmpty ? workerName[0].toUpperCase() : 'O',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade800),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          workerName,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                        ),
                                        Text(
                                          'ID: ${stn.employeeId.isNotEmpty ? stn.employeeId : "Active"} • Machine: ${stn.machineCode}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.green.shade300),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(color: Colors.green.shade600, shape: BoxShape.circle),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'ON DUTY',
                                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green.shade800),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // Location row
                              Row(
                                children: [
                                  const Icon(Icons.location_on, size: 14, color: Colors.teal),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      'Station: ${stn.stationName}',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.primaryText),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              if (stn.checkinAddress != null && stn.checkinAddress!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Padding(
                                  padding: const EdgeInsets.only(left: 18),
                                  child: Text(
                                    'GPS: ${stn.checkinAddress}',
                                    style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade700),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              if (stn.faultStatus == 'FAULT') ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.red.shade200),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.warning_amber_rounded, size: 15, color: Colors.red.shade700),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'FAULT: ${stn.faultType ?? 'Issue'}${stn.faultNotes != null && stn.faultNotes!.isNotEmpty ? ' — ${stn.faultNotes}' : ''}',
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.red.shade800),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      TextButton(
                                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6)),
                                        onPressed: () => tracker.resolveMachineFault(stn.stationId),
                                        child: const Text('Resolve', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              // Live metrics chips
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                                  children: [
                                    Column(
                                      children: [
                                        Text(
                                          '${stn.todayBottlesReceived}',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.accent),
                                        ),
                                        const Text('Bottles Inflow', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                    Container(width: 1, height: 24, color: Colors.grey.shade300),
                                    Column(
                                      children: [
                                        Text(
                                          '${stn.todayBottlesPacked}',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.warning),
                                        ),
                                        const Text('Packed to Vendor', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                    Container(width: 1, height: 24, color: Colors.grey.shade300),
                                    Column(
                                      children: [
                                        Text(
                                          '${stn.todayCratesPacked}',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.teal),
                                        ),
                                        const Text('Crates Packed', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                                  icon: const Icon(Icons.timeline, size: 15),
                                  label: const Text('Work Report Details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  onPressed: () => _showEmployeeWorkTracksModal(stn),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showEmployeeWorkTracksModal(StationDutyLog stn) {
    String selectedPeriod = 'today';
    String? customStart;
    String? customEnd;
    List<Map<String, dynamic>>? logs;
    bool isLoading = true;

    String effectiveEmpId = stn.employeeId.trim();
    if (effectiveEmpId.isEmpty && stn.employeeName.trim().isNotEmpty) {
      final matched = tracker.registeredEmployees.where(
        (e) => e.fullName.trim().toLowerCase() == stn.employeeName.trim().toLowerCase(),
      );
      if (matched.isNotEmpty) {
        effectiveEmpId = matched.first.employeeId;
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (isLoading && logs == null) {
            ApiService.fetchEmployeeWorkTracks(
              employeeId: effectiveEmpId,
              period: selectedPeriod,
              startDate: customStart,
              endDate: customEnd,
            ).then((res) {
              if (ctx.mounted) {
                setModalState(() {
                  logs = res ?? [];
                  isLoading = false;
                });
              }
            });
          }
          const shiftTypes = {'SHIFT_CHECKIN', 'SHIFT_CHECKOUT', 'AUTO_CHECKOUT_12H', 'AUTO_GEOFENCE_1KM'};
          final currentLogs = (logs ?? []).where((l) => !shiftTypes.contains('${l['entryType']}')).toList();
          final totalBottles = currentLogs.fold<int>(0, (sum, l) => sum + (int.tryParse('${l['bottleCount'] ?? 0}') ?? 0));
          final totalCrates = currentLogs.fold<int>(0, (sum, l) => sum + (int.tryParse('${l['crateCount'] ?? 0}') ?? 0));
          final totalCash = currentLogs.fold<double>(0, (sum, l) {
            if ('${l['entryType']}' == 'CASH_EXCHANGE') {
              final m = RegExp(r'₹(\d+(?:\.\d+)?)').firstMatch('${l['vendorName'] ?? ''} ${l['details'] ?? ''}');
              if (m != null) return sum + (double.tryParse(m.group(1)!) ?? 0);
            }
            return sum;
          });

          return DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.5,
            maxChildSize: 0.94,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.timeline, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          effectiveEmpId.isNotEmpty ? '${stn.employeeName} ($effectiveEmpId)' : stn.employeeName,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.schedule_rounded, size: 16),
                        label: const Text('Shift Timings', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ShiftAttendanceScreen(
                                employeeId: effectiveEmpId.isNotEmpty ? effectiveEmpId : null,
                                employeeName: stn.employeeName,
                              ),
                            ),
                          );
                        },
                      ),
                      if (currentLogs.isNotEmpty)
                        IconButton(
                          tooltip: tr('export_csv'),
                          icon: const Icon(Icons.download_outlined, size: 20, color: AppColors.primary),
                          onPressed: () async {
                            final buf = StringBuffer('EntryType,CreatedAtIST,MachineCode,Bottles,Crates,VendorOrCash,Details\n');
                            for (final l in currentLogs) {
                              final istTime = formatIstTimestamp(l['createdAt']?.toString());
                              buf.writeln('"${l['entryType'] ?? ''}","$istTime","${l['machineCode'] ?? ''}",${l['bottleCount'] ?? 0},${l['crateCount'] ?? 0},"${l['vendorName'] ?? ''}","${l['details'] ?? ''}"');
                            }
                            await Clipboard.setData(ClipboardData(text: buf.toString()));
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(content: Text('CSV work report copied to clipboard!'), backgroundColor: Colors.green),
                              );
                            }
                          },
                        ),
                      IconButton(icon: const Icon(Icons.close, size: 20), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in [
                        ('today', 'Today'),
                        ('weekly', 'Weekly'),
                        ('monthly', 'Monthly'),
                        ('quarterly', 'Quarterly'),
                        ('half_yearly', 'Half-Yearly'),
                        ('yearly', 'Yearly'),
                        ('custom', customStart != null ? '$customStart..$customEnd' : 'Custom'),
                      ])
                        ChoiceChip(
                          label: Text(p.$2, style: const TextStyle(fontSize: 11)),
                          selected: selectedPeriod == p.$1,
                          onSelected: (_) async {
                            if (p.$1 == 'custom') {
                              final range = await showDateRangePicker(
                                context: ctx,
                                firstDate: DateTime(2024),
                                lastDate: DateTime.now().add(const Duration(days: 1)),
                              );
                              if (range != null) {
                                setModalState(() {
                                  selectedPeriod = 'custom';
                                  customStart = range.start.toIso8601String().substring(0, 10);
                                  customEnd = range.end.toIso8601String().substring(0, 10);
                                  isLoading = true;
                                  logs = null;
                                });
                              }
                            } else {
                              setModalState(() {
                                selectedPeriod = p.$1;
                                customStart = null;
                                customEnd = null;
                                isLoading = true;
                                logs = null;
                              });
                            }
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
                    child: Wrap(
                      alignment: WrapAlignment.spaceAround,
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Text('Entries: ${currentLogs.length}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        Text('Bottles: $totalBottles', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primary)),
                        Text('Crates: $totalCrates', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.teal)),
                        Text('Cash: ₹${totalCash.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : currentLogs.isEmpty
                            ? const Center(child: Text('No work logs found for this period.', style: TextStyle(color: AppColors.textSecondary)))
                            : ListView.separated(
                                controller: scrollCtrl,
                                itemCount: currentLogs.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final l = currentLogs[i];
                                  return Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: Colors.grey.shade200),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${l['entryType'] ?? 'UPDATE'}',
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primary),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              formatIstTimestamp(l['createdAt']?.toString()),
                                              style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text('Station: ${l['machineCode'] ?? ''} • Bottles: ${l['bottleCount'] ?? 0} • Crates: ${l['crateCount'] ?? 0}', style: const TextStyle(fontSize: 12)),
                                        if ((l['vendorName'] ?? '').toString().isNotEmpty)
                                          Text('${l['vendorName']}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.primaryText)),
                                        if ((l['details'] ?? '').toString().isNotEmpty)
                                          Text('${l['details']}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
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
        },
      ),
    );
  }

  void _showFaultHistoryModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final logs = tracker.faultLogs;
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.94,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.notifications_active, color: Colors.red.shade700),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('Machine Fault History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                      IconButton(icon: const Icon(Icons.close, size: 20), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: logs.isEmpty
                        ? const Center(child: Text('No machine faults reported yet.', style: TextStyle(color: AppColors.textSecondary)))
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: logs.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final f = logs[i];
                              final isOpen = f.status == 'OPEN';
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isOpen ? Colors.red.shade50 : Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: isOpen ? Colors.red.shade200 : Colors.green.shade200),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${f.stationName} (${f.machineCode})',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: isOpen ? Colors.red : Colors.green,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(f.status, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text('Fault: ${f.faultType}', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: isOpen ? Colors.red.shade900 : Colors.black87)),
                                    if (f.notes.isNotEmpty) Text('Notes: ${f.notes}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'By: ${f.reportedByName} (${f.reportedById}) • ${f.timestamp}',
                                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isOpen)
                                          TextButton(
                                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                            onPressed: () {
                                              tracker.resolveMachineFault(f.stationId);
                                              setModalState(() {});
                                            },
                                            child: const Text('Resolve', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                          ),
                                      ],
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
        },
      ),
    );
  }

  void _showStaffRosterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final staff = tracker.registeredEmployees.where((e) => e.employeeId != 'ADMIN-01').toList();

        return Container(
          padding: const EdgeInsets.all(20),
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Staff Directory (${staff.length} Employees)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(),
              if (staff.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.badge_outlined, size: 56, color: Colors.grey.shade400),
                        const SizedBox(height: 10),
                        const Text('No employees provisioned yet.', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.person_add),
                          label: const Text('+ Add First Employee'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _showAddEmployeeModal();
                          },
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: staff.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      final emp = staff[idx];
                      final upId = emp.employeeId.toUpperCase();
                      final isSup = emp.role == 'supervisor' || upId.startsWith('SUP-');
                      final isMgr = emp.role == 'manager' || upId.startsWith('MGR-');
                      final roleLabel = isMgr ? 'Manager' : (isSup ? 'Hub Supervisor' : 'Field Operator');
                      final roleColor = isMgr ? Colors.deepPurple : (isSup ? Colors.indigo : Colors.teal);
                      return Card(
                        elevation: 1.5,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: roleColor.withOpacity(0.12),
                                    child: Text(
                                      emp.fullName.isNotEmpty ? emp.fullName[0].toUpperCase() : 'E',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: roleColor),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          emp.fullName,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.blue.shade50,
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: Colors.blue.shade200),
                                              ),
                                              child: Text(
                                                '🪪 ${emp.employeeId}',
                                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10.5, color: Colors.blue.shade900),
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: roleColor.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                roleLabel,
                                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: roleColor),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!tracker.isSupervisorRestricted) ...[
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined, color: AppColors.primary, size: 20),
                                      tooltip: tr('edit_staff'),
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        showEditStaffSheet(context, emp);
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                      tooltip: 'Remove Employee',
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        _confirmDeleteEmployee(emp);
                                      },
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    isSup || isMgr ? Icons.hub_outlined : Icons.location_on_outlined,
                                    size: 14,
                                    color: isSup || isMgr ? Colors.indigo : Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      isMgr
                                          ? 'Scope: All Hubs'
                                          : (isSup
                                              ? '${tr('assigned_hubs_label')}: ${emp.assignedZone}'
                                              : 'Station: ${emp.assignedStationName ?? "Unassigned"}'),
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.phone_android_outlined, size: 13, color: Colors.grey),
                                      const SizedBox(width: 4),
                                      Text(
                                        emp.mobileNumber.isNotEmpty ? emp.mobileNumber : 'No mobile',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: Colors.amber.shade200),
                                    ),
                                    child: Text(
                                      'Pass: ${emp.password}',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.amber.shade900),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _confirmDeleteEmployee(RegisteredEmployee emp) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.warning_amber_rounded, color: Colors.red),
            ),
            const SizedBox(width: 10),
            const Text('Remove Employee?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(
          'Are you sure you want to remove "${emp.fullName}" (${emp.employeeId})?\n\n'
          'This will revoke their login access, unassign them from ${emp.assignedStationName ?? "their station"}, and permanently remove them from the Hostinger database.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Removing ${emp.fullName} from cloud database...')),
              );
              final success = await tracker.deleteEmployee(emp.employeeId);
              await tracker.syncWithCloud();
              if (mounted) {
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(success
                        ? 'Employee "${emp.fullName}" removed successfully.'
                        : 'Employee removed locally.'),
                    backgroundColor: success ? Colors.green : Colors.orange,
                  ),
                );
              }
            },
            child: const Text('Yes, Remove'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteStation(StationDutyLog stn) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.warning_amber_rounded, color: Colors.red),
            ),
            const SizedBox(width: 10),
            const Text('Delete Station?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(
          'Are you sure you want to delete station "${stn.stationName}" (${stn.stationId})?\n\n'
          'This will remove it from the fleet grid and unassign any employee linked to it in Hostinger.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Deleting station ${stn.stationId} from database...')),
              );
              final ok = await tracker.deleteStation(stn.stationId);
              await tracker.syncWithCloud();
              if (mounted) {
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok
                        ? 'Station "${stn.stationName}" deleted successfully.'
                        : 'Station deleted locally.'),
                    backgroundColor: ok ? Colors.green : Colors.orange,
                  ),
                );
              }
            },
            child: const Text('Yes, Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final baseStations = tracker.visibleStations;
    final availableStates = tracker.stateNames;
    final effectiveState = (_selectedState == 'All' || availableStates.contains(_selectedState)) ? _selectedState : 'All';
    final availableDistricts = tracker.districtsForState(effectiveState);
    final effectiveDistrict = (_selectedDistrict == 'All' || availableDistricts.contains(_selectedDistrict)) ? _selectedDistrict : 'All';
    final availableFilterHubs = tracker.isSupervisorRestricted
        ? tracker.supervisorHubs
        : tracker.hubsForDistrict(effectiveState, effectiveDistrict);
    final effectiveZone = (_selectedZone == 'All' || availableFilterHubs.any((h) => h.toLowerCase() == _selectedZone.toLowerCase()))
        ? _selectedZone
        : 'All';
    final stations = baseStations.where((s) {
      if (effectiveState != 'All' && s.stateName.toLowerCase() != effectiveState.toLowerCase()) return false;
      if (effectiveDistrict != 'All' && s.districtName.toLowerCase() != effectiveDistrict.toLowerCase()) return false;
      if (effectiveZone != 'All' && s.zone.toLowerCase() != effectiveZone.toLowerCase()) return false;
      return true;
    }).toList();
    final totalPresent = stations.where((s) => s.isPresent).length;
    final totalReceived = stations.fold<int>(0, (sum, s) => sum + s.todayBottlesReceived);
    final totalPacked = stations.fold<int>(0, (sum, s) => sum + s.todayBottlesPacked);
    final totalCrates = stations.fold<int>(0, (sum, s) => sum + s.todayCratesPacked);
    final totalDamaged = stations.fold<int>(0, (sum, s) => sum + s.todayBottlesDamaged);
    final totalDispatchedBottles = stations.fold<int>(0, (sum, s) => sum + s.todayBottlesDispatched);
    final totalDispatchedCrates = stations.fold<int>(0, (sum, s) => sum + s.todayCratesDispatched);
    final missedCheckouts = stations.where((s) => s.missedCheckout).toList();
    final totalCashHandedOut = tracker.cashExchanges.fold<double>(0, (sum, e) => sum + e.cashPaidToCustomer);
    final totalExchangedBottles = tracker.cashExchanges.fold<int>(0, (sum, e) => sum + e.bottlesCollected);
    final activeStaffCount = tracker.registeredEmployees.where((e) => e.employeeId != 'ADMIN-01').length;

    final filtered = stations.where((s) {
      final matchesSearch = s.stationName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.machineCode.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.employeeName.toLowerCase().contains(_searchQuery.toLowerCase());

      final isActiveOperator = s.isPresent && s.employeeId.isNotEmpty && s.employeeName != 'Unassigned';
      final matchesFilter = _filter == 'All' ||
          (_filter == 'Present' && isActiveOperator) ||
          (_filter == 'Absent' && !isActiveOperator);

      return matchesSearch && matchesFilter;
    }).toList();

    final isMobile = MediaQuery.of(context).size.width < 600;
    final isDark = context.isDark;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Row(
          children: [
            Flexible(
              child: Text(
                isMobile ? (LanguageService().isTamil ? 'கண்காணிப்பு' : 'Fleet Monitor') : tr('admin_monitor_title'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            LivePulseIndicator(color: isDark ? AppColors.darkSuccess : AppColors.success, size: 7),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.map_rounded, color: AppColors.primary),
            tooltip: 'Live Route & Exports',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LiveRouteTrackingScreen()),
            ),
          ),
          const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 10, bottom: 10, right: 6),
              child: ThemeToggleButton(isCompact: true),
            ),
          ),
          const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 10, bottom: 10, right: 6),
              child: LanguageToggleButton(isCompact: true),
            ),
          ),
          Builder(builder: (_) {
            final alertCount = tracker.faultLogs.where((f) => f.status == 'OPEN').length +
                tracker.openComplaintsCount +
                tracker.pendingApprovalsCount;
            return Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.notifications_outlined,
                    color: alertCount > 0 ? Colors.red.shade700 : Colors.blueGrey,
                  ),
                  tooltip: tr('activity_center'),
                  onPressed: () => showActivityCenterSheet(context),
                ),
                if (alertCount > 0)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      child: Text(
                        '$alertCount',
                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            );
          }),
          IconButton(
            icon: const Icon(Icons.sync, color: Colors.blueAccent),
            tooltip: tr('sync_cloud'),
            onPressed: () async {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('sync_cloud') + '...')));
              await tracker.syncWithCloud();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('cloud_sync_complete')), backgroundColor: Colors.green));
              }
            },
          ),
          if (isMobile) ...[
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: 'More Fleet Options',
              onSelected: (val) {
                if (val == 'cash') {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const CashReconciliationScreen()));
                } else if (val == 'leaves') {
                  showLeaveManagementSheet(context, initialShowApprovals: true);
                } else if (val == 'complaints') {
                  showCustomerComplaintsBoardSheet(context);
                } else if (val == 'faults') {
                  _showFaultHistoryModal();
                } else if (val == 'hubs') {
                  showManageHubsSheet(context);
                } else if (val == 'staff_roster') {
                  _showStaffRosterSheet();
                } else if (val == 'staff_mgmt') {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminStaffManagementScreen()));
                } else if (val == 'gate_pass') {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const GatePassHistoryScreen()));
                } else if (val == 'shift_attendance') {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ShiftAttendanceScreen()));
                } else if (val == 'login_logs') {
                  _showLeadershipLoginLogsModal();
                } else if (val == 'reset_day') {
                  showDialog(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Reset Today\'s Counters?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      content: const Text('This resets today\'s Received, Packed & Crates counters to 0 across all stations while keeping Work History intact.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Cancel')),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                          onPressed: () async {
                            Navigator.pop(dCtx);
                            final ok = await tracker.resetDailyStationCounters();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(ok ? 'Daily counters reset cleanly!' : 'Reset locally.'), backgroundColor: Colors.green),
                              );
                            }
                          },
                          child: const Text('Reset Now'),
                        ),
                      ],
                    ),
                  );
                } else if (val == 'logout') {
                  confirmAndLogout(
                    context: context,
                    tracker: tracker,
                    loginScreenBuilder: () => const SimpleLoginScreen(),
                  );
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'leaves',
                  child: Row(
                    children: [
                      const Icon(Icons.event_note_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${tr('leave_management')} (${tracker.pendingApprovalsCount})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'complaints',
                  child: Row(
                    children: [
                      const Icon(Icons.support_agent_rounded, color: Colors.deepOrange, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${tr('complaints_board')} (${tracker.openComplaintsCount})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'faults',
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Machine Faults (${tracker.faultLogs.where((f) => f.status == 'OPEN').length})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'cash',
                  child: Row(
                    children: [
                      const Icon(Icons.currency_rupee, color: Colors.green, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          LanguageService().isTamil ? 'ரொக்க தணிக்கை' : 'Cash Audit (Float)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'staff_roster',
                  child: Row(
                    children: [
                      const Icon(Icons.badge_outlined, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          LanguageService().isTamil ? 'பணியாளர் பட்டியல்' : 'Staff Directory',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'staff_mgmt',
                  child: Row(
                    children: [
                      const Icon(Icons.people_alt_outlined, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          LanguageService().isTamil ? 'பணியாளர் மேலாண்மை' : 'Staff Management',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'gate_pass',
                  child: Row(
                    children: [
                      const Icon(Icons.receipt_long, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          LanguageService().isTamil ? 'லாரி கேட் பாஸ்' : 'Truck Gate Passes',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'shift_attendance',
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded, color: Colors.teal, size: 20),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('Shift Attendance & Timings', overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'login_logs',
                  child: Row(
                    children: [
                      const Icon(Icons.login_rounded, color: Colors.indigo, size: 20),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('Staff Login Times', overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ),
                if (!tracker.isSupervisorRestricted) ...[
                  PopupMenuItem(
                    value: 'hubs',
                    child: Row(
                      children: [
                        const Icon(Icons.hub_rounded, color: Colors.indigo, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(tr('manage_hubs'), overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'reset_day',
                    child: Row(
                      children: [
                        const Icon(Icons.restart_alt, color: Colors.orange, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr('reset_daily_counters'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'logout',
                  child: Row(
                    children: [
                      const Icon(Icons.logout, color: Colors.redAccent, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tr('logout'),
                          style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ] else ...[
            if (!tracker.isSupervisorRestricted)
              IconButton(
                icon: const Icon(Icons.hub_rounded, color: Colors.indigo),
                tooltip: tr('manage_hubs'),
                onPressed: () => showManageHubsSheet(context),
              ),
            IconButton(
              icon: const Icon(Icons.event_note_rounded, color: AppColors.primary),
              tooltip: '${tr('leave_management')} (${tracker.pendingApprovalsCount})',
              onPressed: () => showLeaveManagementSheet(context, initialShowApprovals: true),
            ),
            IconButton(
              icon: const Icon(Icons.support_agent_rounded, color: Colors.deepOrange),
              tooltip: '${tr('complaints_board')} (${tracker.openComplaintsCount})',
              onPressed: () => showCustomerComplaintsBoardSheet(context),
            ),
            IconButton(
              icon: const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
              tooltip: 'Machine Faults (${tracker.faultLogs.where((f) => f.status == 'OPEN').length})',
              onPressed: _showFaultHistoryModal,
            ),
            IconButton(
              icon: const Icon(Icons.currency_rupee, color: Colors.green),
              tooltip: tr('cash_audit_title'),
              onPressed: () {
                Navigator.push(
                  context,
                  FadeSlidePageRoute(builder: (_) => const CashReconciliationScreen()),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.badge_outlined),
              tooltip: tr('view_all_staff'),
              onPressed: _showStaffRosterSheet,
            ),
            IconButton(
              icon: const Icon(Icons.people_alt_outlined),
              tooltip: tr('staff_management_title'),
              onPressed: () {
                Navigator.push(
                  context,
                  FadeSlidePageRoute(builder: (_) => const AdminStaffManagementScreen()),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.receipt_long),
              tooltip: tr('gate_pass_title'),
              onPressed: () {
                Navigator.push(
                  context,
                  FadeSlidePageRoute(builder: (_) => const GatePassHistoryScreen()),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.redAccent),
              tooltip: tr('logout'),
              onPressed: () {
                confirmAndLogout(
                  context: context,
                  tracker: tracker,
                  loginScreenBuilder: () => const SimpleLoginScreen(),
                );
              },
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => tracker.syncWithCloud(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. SCROLLABLE UPPER FLEET TOTALS & ACTIONS
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                color: context.scaffoldBg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (stations.any((s) => s.faultStatus == 'FAULT')) ...[
                      CinematicEntrance(
                        index: 0,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.softTint(AppColors.error, lightAlpha: 0.08, darkAlpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: (isDark ? AppColors.darkError : AppColors.error).withOpacity(0.45)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  LivePulseIndicator(color: isDark ? AppColors.darkError : AppColors.error, size: 7),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Machine Faults Reported (${stations.where((s) => s.faultStatus == 'FAULT').length})',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: isDark ? AppColors.darkError : Colors.red.shade800),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ...stations.where((s) => s.faultStatus == 'FAULT').map((fStn) => Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '• ${fStn.stationName} (${fStn.machineCode}): ${fStn.faultType ?? 'Issue'}${fStn.faultNotes != null && fStn.faultNotes!.isNotEmpty ? ' — ${fStn.faultNotes}' : ''}',
                                            style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextPrimary : Colors.red.shade900),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        TextButton(
                                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
                                          onPressed: () => tracker.resolveMachineFault(fStn.stationId),
                                          child: const Text('Resolve', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                        ),
                                      ],
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (isMobile) ...[
                      CinematicEntrance(
                        index: 1,
                        child: Row(
                          children: [
                            Expanded(
                              child: _statPill(
                                context,
                                tr('locations'),
                                stations.length,
                                '${stations.length}',
                                Icons.location_on_rounded,
                                isDark ? AppColors.accentCyan : AppColors.primary,
                                onTap: _showAllLocationsModal,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _statPill(
                                context,
                                tr('staff_on_duty'),
                                totalPresent,
                                '$totalPresent',
                                Icons.person_rounded,
                                isDark ? AppColors.darkSuccess : AppColors.success,
                                showPulse: totalPresent > 0,
                                onTap: _showStaffOnDutyModal,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      CinematicEntrance(
                        index: 2,
                        child: Row(
                          children: [
                            Expanded(
                              child: _statPill(
                                context,
                                tr('total_received'),
                                totalReceived,
                                '$totalReceived',
                                Icons.arrow_downward_rounded,
                                isDark ? const Color(0xFF60A5FA) : AppColors.accent,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _statPill(
                                context,
                                tr('total_packed'),
                                totalPacked,
                                '$totalPacked ($totalCrates crt)',
                                Icons.inventory_2_rounded,
                                isDark ? AppColors.darkWarning : AppColors.warning,
                                countSuffix: ' ($totalCrates crt)',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      CinematicEntrance(
                        index: 1,
                        child: Row(
                          children: [
                            Expanded(
                              child: _statPill(
                                context,
                                tr('locations'),
                                stations.length,
                                '${stations.length}',
                                Icons.location_on_rounded,
                                isDark ? AppColors.accentCyan : AppColors.primary,
                                onTap: _showAllLocationsModal,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _statPill(
                                context,
                                tr('staff_on_duty'),
                                totalPresent,
                                '$totalPresent',
                                Icons.person_rounded,
                                isDark ? AppColors.darkSuccess : AppColors.success,
                                showPulse: totalPresent > 0,
                                onTap: _showStaffOnDutyModal,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _statPill(
                                context,
                                tr('total_received'),
                                totalReceived,
                                '$totalReceived',
                                Icons.arrow_downward_rounded,
                                isDark ? const Color(0xFF60A5FA) : AppColors.accent,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _statPill(
                                context,
                                tr('total_packed'),
                                totalPacked,
                                '$totalPacked ($totalCrates crt)',
                                Icons.inventory_2_rounded,
                                isDark ? AppColors.darkWarning : AppColors.warning,
                                countSuffix: ' ($totalCrates crt)',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // Harmonized Action Bar for Add Employee & Add Location & Manage Hubs
                    CinematicEntrance(
                      index: 3,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: context.softTint(isDark ? AppColors.accentCyan : AppColors.info, lightAlpha: 0.08, darkAlpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: (isDark ? AppColors.accentCyan : AppColors.info).withOpacity(0.30)),
                        ),
                        child: isMobile
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('fleet_management_actions'),
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: context.brandAccent),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Staff: $activeStaffCount Provisioned | Stations: ${stations.length} Total',
                                        style: TextStyle(fontSize: 11, color: context.secondaryText),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: isDark ? Colors.tealAccent.shade200 : Colors.teal.shade800,
                                            backgroundColor: context.softTint(Colors.teal, lightAlpha: 0.07, darkAlpha: 0.15),
                                            side: BorderSide(color: (isDark ? Colors.tealAccent : Colors.teal.shade400).withOpacity(0.6), width: 1.2),
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                            minimumSize: const Size(0, 36),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                          icon: const Icon(Icons.add_location_alt, size: 15),
                                          label: Text(tr('add_location'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          onPressed: _showAddLocationModal,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: isDark ? AppColors.darkSuccess : Colors.green.shade800,
                                            backgroundColor: context.softTint(AppColors.success, lightAlpha: 0.08, darkAlpha: 0.16),
                                            side: BorderSide(color: (isDark ? AppColors.darkSuccess : Colors.green.shade600).withOpacity(0.7), width: 1.2),
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                            minimumSize: const Size(0, 36),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                          icon: const Icon(Icons.person_add, size: 15),
                                          label: Text(tr('add_employee'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          onPressed: () => _showAddEmployeeModal(),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (!tracker.isSupervisorRestricted) ...[
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: isDark ? const Color(0xFFA5B4FC) : Colors.indigo.shade800,
                                          backgroundColor: context.softTint(Colors.indigo, lightAlpha: 0.08, darkAlpha: 0.18),
                                          side: BorderSide(color: (isDark ? const Color(0xFF818CF8) : Colors.indigo.shade400).withOpacity(0.6), width: 1.2),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          minimumSize: const Size(0, 36),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        icon: const Icon(Icons.hub_rounded, size: 15),
                                        label: Text('${tr('manage_hubs')} (${tracker.hubNames.length})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                        onPressed: () => showManageHubsSheet(context),
                                      ),
                                    ),
                                  ],
                                ],
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          tr('fleet_management_actions'),
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: context.brandAccent),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Staff: $activeStaffCount Provisioned | Stations: ${stations.length} Total',
                                          style: TextStyle(fontSize: 11, color: context.secondaryText),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  if (!tracker.isSupervisorRestricted) ...[
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: isDark ? const Color(0xFFA5B4FC) : Colors.indigo.shade800,
                                        backgroundColor: context.softTint(Colors.indigo, lightAlpha: 0.08, darkAlpha: 0.18),
                                        side: BorderSide(color: (isDark ? const Color(0xFF818CF8) : Colors.indigo.shade400).withOpacity(0.6), width: 1.2),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        minimumSize: const Size(0, 36),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      icon: const Icon(Icons.hub_rounded, size: 15),
                                      label: Text(tr('manage_hubs'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      onPressed: () => showManageHubsSheet(context),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: isDark ? Colors.tealAccent.shade200 : Colors.teal.shade800,
                                      backgroundColor: context.softTint(Colors.teal, lightAlpha: 0.07, darkAlpha: 0.15),
                                      side: BorderSide(color: (isDark ? Colors.tealAccent : Colors.teal.shade400).withOpacity(0.6), width: 1.2),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      minimumSize: const Size(0, 36),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    icon: const Icon(Icons.add_location_alt, size: 15),
                                    label: Text(tr('add_location'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    onPressed: _showAddLocationModal,
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: isDark ? AppColors.darkSuccess : Colors.green.shade800,
                                      backgroundColor: context.softTint(AppColors.success, lightAlpha: 0.08, darkAlpha: 0.16),
                                      side: BorderSide(color: (isDark ? AppColors.darkSuccess : Colors.green.shade600).withOpacity(0.7), width: 1.2),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      minimumSize: const Size(0, 36),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    icon: const Icon(Icons.person_add, size: 15),
                                    label: Text(tr('add_employee'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    onPressed: () => _showAddEmployeeModal(),
                                  ),
                                ],
                              ),
                      ),
                    ),

                    if (missedCheckouts.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: context.softTint(AppColors.error, lightAlpha: 0.08, darkAlpha: 0.18),
                          border: Border.all(color: (isDark ? AppColors.darkError : Colors.red.shade300)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, color: isDark ? AppColors.darkError : Colors.redAccent, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Missed Check-Out Alert (12h Auto-Closed): '
                                '${missedCheckouts.map((m) => '${m.employeeName} @ ${m.stationName} (${m.zone})').join(', ')}',
                                style: TextStyle(color: isDark ? AppColors.darkTextPrimary : Colors.red.shade900, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: context.softTint(Colors.indigo, lightAlpha: 0.07, darkAlpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: (isDark ? const Color(0xFF6366F1) : Colors.indigo.shade200).withOpacity(0.5)),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            tracker.isSupervisorRestricted
                                ? '${tracker.currentHrmsZone} ${tr('zone_summary_label')}:'
                                : (effectiveZone == 'All' ? '${tr('all_zones_summary')}:' : '$effectiveZone ${tr('zone_summary_label')}:'),
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isDark ? const Color(0xFFA5B4FC) : Colors.indigo),
                          ),
                          Text('${tr('truck_dispatched_label')}: $totalDispatchedBottles ${tr('bottles_unit')} ($totalDispatchedCrates ${tr('crates_unit')})',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? const Color(0xFFD8B4FE) : Colors.deepPurple)),
                          Text('${tr('damaged_bottles')}: $totalDamaged ${tr('bottles_unit')}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? const Color(0xFFFCD34D) : Colors.brown)),
                        ],
                      ),
                    ),
                    if (!tracker.isSupervisorRestricted && (availableStates.length > 1 || availableDistricts.length > 1)) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: effectiveState,
                              isDense: true,
                              decoration: InputDecoration(
                                labelText: 'State',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              items: ['All', ...availableStates]
                                  .map((st) => DropdownMenuItem(value: st, child: Text(st == 'All' ? 'All States' : st, style: const TextStyle(fontSize: 12))))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedState = val;
                                    _selectedDistrict = 'All';
                                    _selectedZone = 'All';
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: effectiveDistrict,
                              isDense: true,
                              decoration: InputDecoration(
                                labelText: 'District',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              items: ['All', ...availableDistricts]
                                  .map((dt) => DropdownMenuItem(value: dt, child: Text(dt == 'All' ? 'All Districts' : dt, style: const TextStyle(fontSize: 12))))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedDistrict = val;
                                    _selectedZone = 'All';
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (!tracker.isSupervisorRestricted || availableFilterHubs.length > 1) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            for (final z in ['All', ...availableFilterHubs]) ...[
                              Builder(builder: (_) {
                                final isSelected = effectiveZone == z;
                                final label = z == 'All' ? tr('all_hubs') : z;
                                final activeBg = isDark ? AppColors.accent : Colors.blue.shade700;
                                return InkWell(
                                  onTap: () => setState(() => _selectedZone = z),
                                  borderRadius: BorderRadius.circular(10),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: isSelected ? activeBg : context.cardBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: isSelected ? activeBg : context.borderColor),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (isSelected) ...[
                                          const Icon(Icons.check, size: 15, color: Colors.white),
                                          const SizedBox(width: 6),
                                        ],
                                        Text(
                                          label,
                                          softWrap: false,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isSelected ? Colors.white : context.primaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                              const SizedBox(width: 8),
                            ],
                            if (!tracker.isSupervisorRestricted)
                              InkWell(
                                onTap: () => showManageHubsSheet(context),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: context.softTint(Colors.indigo, lightAlpha: 0.08, darkAlpha: 0.18),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: (isDark ? const Color(0xFF818CF8) : Colors.indigo.shade300)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.tune_rounded, size: 14, color: isDark ? const Color(0xFFA5B4FC) : Colors.indigo.shade800),
                                      const SizedBox(width: 5),
                                      Text(
                                        tr('manage_hubs'),
                                        softWrap: false,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isDark ? const Color(0xFFE0E7FF) : Colors.indigo.shade900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (totalCashHandedOut > 0) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            FadeSlidePageRoute(builder: (_) => const CashReconciliationScreen()),
                          );
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: context.softTint(AppColors.success, lightAlpha: 0.09, darkAlpha: 0.18),
                            border: Border.all(color: (isDark ? AppColors.darkSuccess : Colors.green.shade300).withOpacity(0.7)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.currency_rupee, color: isDark ? AppColors.darkSuccess : Colors.green.shade800, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${tr('manual_cash_banner_label')}: ₹${totalCashHandedOut.toStringAsFixed(0)} ($totalExchangedBottles ${tr('bottles_unit')})',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextPrimary : Colors.green.shade900, fontSize: 13),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(color: isDark ? AppColors.darkSuccess : Colors.green.shade700, borderRadius: BorderRadius.circular(12)),
                                child: Text(tr('audit_float'), style: TextStyle(color: isDark ? const Color(0xFF052E16) : Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 2. STICKY / PINNED SEARCH & FILTER BAR
            SliverPersistentHeader(
              pinned: true,
              delegate: _FleetFilterHeaderDelegate(
                searchController: _searchCtrl,
                onSearchChanged: (val) => setState(() => _searchQuery = val),
                selectedFilter: _filter,
                onFilterChanged: (filter) => setState(() => _filter = filter),
                onViewAllStaff: _showStaffRosterSheet,
                isTamil: LanguageService().isTamil,
                isDark: ThemeService().isDarkMode,
              ),
            ),

            // 3. SCROLLABLE STATION LIST
            if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search_off, size: 56, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text(
                        tr('no_stations_match'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final stn = filtered[index];
                      final isVacant = stn.employeeName == 'Unassigned' || stn.employeeName.isEmpty;
                      final onLeaveToday = tracker.hasApprovedLeaveToday(stn.employeeId);
                      final hasFault = stn.faultStatus == 'FAULT';
                      final statusAccent = hasFault
                          ? (isDark ? AppColors.darkError : AppColors.error)
                          : (stn.isPresent
                              ? (isDark ? AppColors.darkSuccess : AppColors.success)
                              : (onLeaveToday ? (isDark ? AppColors.darkWarning : AppColors.warning) : (isDark ? AppColors.darkTextSecondary : Colors.redAccent)));

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: CinematicEntrance(
                          index: index,
                          child: AccentStationCard(
                            accentColor: statusAccent,
                            onTap: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                                builder: (_) => LocationDetailsModal(
                                  station: stn,
                                  onAdd: _showAddLocationModal,
                                  onAddEmployee: () => _showAddEmployeeModal(preselectedStationId: stn.stationId),
                                  onEdit: () => _showEditStationModal(stn),
                                  onDelete: tracker.isSupervisorRestricted ? null : () => _confirmDeleteStation(stn),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(stn.stationName, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: context.primaryText)),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Station ID: ${stn.stationId} | Machine: ${stn.machineCode} • ${stn.zone} Hub'
                                              '${stn.isPresent && stn.lastCheckinAt != null ? ' • In: ${stn.lastCheckinAt}' : ''}'
                                              '${stn.isPresent && stn.lastGpsAt != null && stn.lastGpsAt!.isNotEmpty ? ' • GPS: ${stn.lastGpsAt}' : ''}',
                                              style: TextStyle(fontSize: 11, color: context.secondaryText),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          if (stn.isPresent && stn.checkinLatitude != null) ...[
                                            IconButton(
                                              icon: Icon(Icons.my_location, size: 18, color: isDark ? AppColors.darkSuccess : Colors.green),
                                              tooltip: 'GPS Verified (${stn.checkinLatitude!.toStringAsFixed(3)}, ${stn.checkinLongitude!.toStringAsFixed(3)})',
                                              onPressed: () {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text('Staff check-in GPS verified: ${stn.checkinLatitude!.toStringAsFixed(4)}, ${stn.checkinLongitude!.toStringAsFixed(4)}'),
                                                    backgroundColor: Colors.green.shade800,
                                                  ),
                                                );
                                              },
                                            ),
                                          ],
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: context.softTint(statusAccent, lightAlpha: 0.12, darkAlpha: 0.22),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: statusAccent.withOpacity(0.45)),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (stn.isPresent) ...[
                                                  LivePulseIndicator(color: statusAccent, size: 6),
                                                  const SizedBox(width: 4),
                                                ],
                                                Text(
                                                  stn.isPresent
                                                      ? tr('staff_present')
                                                      : (onLeaveToday ? tr('on_leave_badge') : tr('no_staff_absent')),
                                                  style: TextStyle(
                                                    color: statusAccent,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),

                                  Row(
                                    children: [
                                      Icon(
                                        Icons.badge,
                                        size: 16,
                                        color: isVacant ? context.secondaryText : context.brandAccent,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          isVacant ? 'Worker: Unassigned' : 'Worker: ${stn.employeeName} (${stn.employeeId})',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isVacant ? context.secondaryText : context.primaryText,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text('Updated: ${stn.lastUpdatedTime}', style: TextStyle(fontSize: 10, color: context.secondaryText)),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // Dedicated Action Buttons Row
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: isVacant
                                                ? Colors.green.shade600
                                                : context.softTint(isDark ? AppColors.accentCyan : Colors.blue, lightAlpha: 0.12, darkAlpha: 0.22),
                                            foregroundColor: isVacant ? Colors.white : (isDark ? AppColors.accentCyan : Colors.blue.shade900),
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                            minimumSize: const Size(0, 34),
                                          ),
                                          icon: Icon(isVacant ? Icons.person_add : Icons.swap_horiz, size: 14),
                                          label: Text(
                                            isVacant ? tr('assign_staff') : tr('reassign_staff'),
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          onPressed: () {
                                            _showReassignStationStaffModal(stn);
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: isDark ? Colors.tealAccent.shade200 : Colors.teal.shade800,
                                            side: BorderSide(color: (isDark ? Colors.tealAccent : Colors.teal.shade400).withOpacity(0.6)),
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                            minimumSize: const Size(0, 34),
                                          ),
                                          icon: const Icon(Icons.edit_note, size: 16),
                                          label: Text(
                                            tr('edit_rename'),
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          onPressed: () {
                                            _showEditStationModal(stn);
                                          },
                                        ),
                                      ),
                                      if (!tracker.isSupervisorRestricted) ...[
                                        const SizedBox(width: 6),
                                        IconButton(
                                          icon: Icon(Icons.delete_outline, color: isDark ? AppColors.darkError : Colors.red, size: 20),
                                          tooltip: tr('delete_station'),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                          onPressed: () {
                                            _confirmDeleteStation(stn);
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                  const Divider(height: 16),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _cardPill(context, tr('customer_deposits'), '${stn.todayBottlesReceived} Bottles', isDark ? AppColors.accentCyan : AppColors.primary),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _cardPill(context, tr('bottles_packed'), '${stn.todayBottlesPacked} Bottles', isDark ? AppColors.darkWarning : AppColors.warning),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _cardPill(context, tr('crates_ready'), '${stn.todayCratesPacked} Crates', isDark ? Colors.tealAccent.shade200 : Colors.teal),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: filtered.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statPill(
    BuildContext context,
    String title,
    int numericValue,
    String val,
    IconData icon,
    Color color, {
    VoidCallback? onTap,
    bool showPulse = false,
    String countSuffix = '',
  }) {
    final content = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.softTint(color, lightAlpha: 0.08, darkAlpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(onTap != null ? 0.42 : 0.25), width: 1.15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(title, style: TextStyle(fontSize: 10.5, color: context.secondaryText, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
              ),
              if (showPulse) ...[
                LivePulseIndicator(color: color, size: 6),
                const SizedBox(width: 3),
              ],
              if (onTap != null) Icon(Icons.touch_app, size: 12, color: color.withOpacity(0.85)),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Flexible(
                child: AnimatedMetricText(
                  value: numericValue,
                  suffix: countSuffix,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: color),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 5),
                Text(tr('view_manage'), style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: color.withOpacity(0.85))),
              ],
            ],
          ),
        ],
      ),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: content,
        ),
      );
    }

    return content;
  }

  Widget _cardPill(BuildContext context, String title, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 9),
      decoration: BoxDecoration(
        color: context.softTint(color, lightAlpha: 0.06, darkAlpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 10, color: context.secondaryText)),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: color)),
        ],
      ),
    );
  }
}

class _FleetFilterHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final String selectedFilter;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onViewAllStaff;
  final bool isTamil;
  final bool isDark;

  _FleetFilterHeaderDelegate({
    required this.searchController,
    required this.onSearchChanged,
    required this.selectedFilter,
    required this.onFilterChanged,
    required this.onViewAllStaff,
    required this.isTamil,
    required this.isDark,
  });

  @override
  double get minExtent => 98.0;

  @override
  double get maxExtent => 98.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final isDark = context.isDark;
    final activeBg = isDark ? AppColors.accent : Colors.blue.shade700;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: context.borderColor,
            width: 1,
          ),
        ),
        boxShadow: overlapsContent
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 38,
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: tr('search_hint'),
                prefixIcon: const Icon(Icons.search, size: 18),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: context.brandAccent, width: 1.5),
                ),
                fillColor: context.surfaceVariantBg,
                filled: true,
              ),
              onChanged: onSearchChanged,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                for (final item in [
                  (tr('all_stations'), 'All'),
                  (tr('present'), 'Present'),
                  (tr('absent'), 'Absent'),
                ]) ...[
                  InkWell(
                    onTap: () => onFilterChanged(item.$2),
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: selectedFilter == item.$2 ? activeBg : context.cardBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selectedFilter == item.$2 ? activeBg : context.borderColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selectedFilter == item.$2) ...[
                            const Icon(Icons.check, size: 15, color: Colors.white),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            item.$1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: selectedFilter == item.$2 ? Colors.white : context.primaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                const SizedBox(width: 4),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.brandAccent,
                    side: BorderSide(color: context.brandAccent.withOpacity(0.45)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.groups, size: 16),
                  label: Text(tr('view_all_staff'), softWrap: false, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  onPressed: onViewAllStaff,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _FleetFilterHeaderDelegate oldDelegate) {
    return oldDelegate.selectedFilter != selectedFilter ||
        oldDelegate.isTamil != isTamil ||
        oldDelegate.isDark != isDark;
  }
}
