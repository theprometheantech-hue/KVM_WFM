import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_service.dart';
import '../../core/localization/language_service.dart';
import '../../core/utils/app_helpers.dart';
import '../../data/models/onboarding_model.dart';
import '../../data/services/tracker_service.dart';
import '../../data/services/api_service.dart';
import 'credentials_success_dialog.dart';
import 'add_employee_sheet.dart';
import 'manage_hubs_sheet.dart';
import 'edit_staff_sheet.dart';
import 'shift_attendance_screen.dart';

class AdminStaffManagementScreen extends StatefulWidget {
  const AdminStaffManagementScreen({super.key});

  @override
  State<AdminStaffManagementScreen> createState() => _AdminStaffManagementScreenState();
}

class _AdminStaffManagementScreenState extends State<AdminStaffManagementScreen> {
  final tracker = TrackerService();
  String _search = '';
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    tracker.addListener(_onTrackerUpdate);
    LanguageService().addListener(_onTrackerUpdate);
    // Silent background sync
    _silentSyncFromBackend();
  }

  @override
  void dispose() {
    tracker.removeListener(_onTrackerUpdate);
    LanguageService().removeListener(_onTrackerUpdate);
    super.dispose();
  }

  void _onTrackerUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _silentSyncFromBackend() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    try {
      final apps = await ApiService.fetchOnboardingApplications();
      if (apps != null && mounted) {
        for (final app in apps) {
          final empId = app['employeeId'] ?? '';
          final idx = tracker.registeredEmployees.indexWhere((e) => e.employeeId == empId);
          final parsedRole = (app['role'] ?? (empId.toString().startsWith('SUP-') ? 'supervisor' : (empId.toString().startsWith('MGR-') ? 'manager' : 'employee'))).toString();
          final parsedZone = (app['assignedZone'] ?? 'North').toString();
          if (idx == -1 && empId.isNotEmpty) {
            tracker.registerNewEmployee(
              RegisteredEmployee(
                employeeId: empId,
                fullName: app['fullName'] ?? 'Staff',
                mobileNumber: app['mobileNumber'] ?? '',
                email: app['email'] ?? '',
                role: parsedRole,
                assignedZone: parsedZone,
                assignedStationId: app['assignedStationId'],
                assignedStationName: app['assignedStationName'] ?? 'Assigned Station',
                password: app['temporaryPassword'] ?? 'Kvm@2026',
                isTemporaryPassword: true,
                passwordSetDate: DateTime.now(),
                submittedDocuments: const [],
                onboardingStatus: 'VERIFIED',
                registeredAt: DateTime.tryParse(app['submittedAt'] ?? '') ?? DateTime.now(),
              ),
            );
          } else if (idx != -1) {
            tracker.registeredEmployees[idx] = tracker.registeredEmployees[idx].copyWith(
              fullName: app['fullName']?.toString(),
              mobileNumber: app['mobileNumber']?.toString(),
              email: app['email']?.toString(),
              role: parsedRole,
              assignedZone: parsedZone,
              assignedStationId: app['assignedStationId']?.toString(),
              assignedStationName: app['assignedStationName']?.toString(),
            );
          }
        }
      }
    } catch (_) {
      // Ignore background sync errors so UI is never blocked
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _showAddLocationDialog() {
    final locationNameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.teal.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.add_location_alt, color: Colors.teal.shade700),
            ),
            const SizedBox(width: 10),
            const Text('Add New Station Location', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Create a new vending machine station in your fleet. It will immediately be available for staff assignment and duty operations.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: locationNameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Location / Station Name *',
                hintText: 'e.g. Vellore New Bus Stand',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(
                labelText: 'Station / Machine Code (Optional)',
                hintText: 'e.g. MCH-VEL-01 (Auto-generated if empty)',
                prefixIcon: Icon(Icons.qr_code),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal.shade700,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Add Station'),
            onPressed: () {
              final locName = locationNameCtrl.text.trim();
              if (!isValidStationName(locName)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Station name must include letters (e.g. Arani Hub), not numbers only.'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
                return;
              }

              final zoneVal = (tracker.isSupervisorRestricted && tracker.currentHrmsZone != 'ALL')
                  ? tracker.currentHrmsZone
                  : 'North';

              final newStation = tracker.addNewStationLocation(
                locationName: locName,
                machineCode: codeCtrl.text.trim().isNotEmpty ? codeCtrl.text.trim() : null,
                zone: zoneVal,
              );

              // Sync to backend in background
              ApiService.addStationLocation(
                locationName: newStation.stationName,
                machineCode: newStation.machineCode,
                zone: zoneVal,
              );

              Navigator.pop(dialogCtx);
              setState(() {});

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Station "${newStation.stationName}" added successfully to fleet!'),
                  backgroundColor: Colors.teal.shade800,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showAddEmployeeDialog() {
    showAddEmployeeSheet(
      context: context,
      tracker: tracker,
      onCreated: (createdEmp) {
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Employee ${createdEmp.fullName} (${createdEmp.employeeId}) provisioned!'),
            backgroundColor: Colors.green,
          ),
        );
        _showCredentialsDialog(createdEmp);
      },
    );
  }

  void _showCredentialsDialog(RegisteredEmployee emp) {
    CredentialsSuccessDialog.show(context, emp);
  }

  @override
  Widget build(BuildContext context) {
    final employees = tracker.registeredEmployees.where((emp) {
      if (emp.employeeId == 'ADMIN-01') return false; // Admin is separate
      final q = _search.toLowerCase();
      return emp.fullName.toLowerCase().contains(q) ||
          emp.employeeId.toLowerCase().contains(q) ||
          emp.mobileNumber.contains(q) ||
          emp.email.toLowerCase().contains(q) ||
          (emp.assignedStationName ?? '').toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Text(
          tr('staff_management_title'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 10, bottom: 10, right: 4),
              child: ThemeToggleButton(isCompact: true),
            ),
          ),
          const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 10, bottom: 10, right: 4),
              child: LanguageToggleButton(isCompact: true),
            ),
          ),
          if (!tracker.isSupervisorRestricted)
            IconButton(
              icon: const Icon(Icons.hub_rounded),
              tooltip: tr('manage_hubs'),
              onPressed: () => showManageHubsSheet(context),
            ),
          IconButton(
            icon: _isSyncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.refresh),
            tooltip: 'Sync Data',
            onPressed: _silentSyncFromBackend,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: context.softTint(AppColors.info, lightAlpha: 0.08, darkAlpha: 0.16),
            child: Row(
              children: [
                Icon(Icons.admin_panel_settings, color: context.brandAccent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Admin Direct Provisioning: Add employees, assign working stations, generate login credentials, or add new station locations to the fleet.',
                    style: TextStyle(fontSize: 13, color: context.primaryText),
                  ),
                ),
              ],
            ),
          ),

          // Search bar & Action Buttons (Responsive for Web & Mobile)
          Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 700;
                final searchField = TextField(
                  decoration: InputDecoration(
                    hintText: 'Search name, ID, mobile, or station...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    filled: true,
                    fillColor: context.surfaceVariantBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    isDense: true,
                  ),
                  onChanged: (val) => setState(() => _search = val),
                );
                final addEmpBtn = SizedBox(
                  height: 40,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: context.isDark ? AppColors.darkSuccess : Colors.green.shade800,
                      backgroundColor: context.softTint(AppColors.success, lightAlpha: 0.08, darkAlpha: 0.16),
                      side: BorderSide(color: (context.isDark ? AppColors.darkSuccess : Colors.green.shade600).withOpacity(0.75), width: 1.2),
                      minimumSize: const Size(0, 40),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    icon: const Icon(Icons.person_add, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tr('add_employee'), maxLines: 1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    ),
                    onPressed: _showAddEmployeeDialog,
                  ),
                );

                final manageHubsBtn = SizedBox(
                  height: 40,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: context.isDark ? const Color(0xFFA5B4FC) : Colors.indigo.shade800,
                      backgroundColor: context.softTint(Colors.indigo, lightAlpha: 0.08, darkAlpha: 0.18),
                      side: BorderSide(color: (context.isDark ? const Color(0xFF818CF8) : Colors.indigo.shade400).withOpacity(0.7), width: 1.2),
                      minimumSize: const Size(0, 40),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    icon: const Icon(Icons.hub_rounded, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tr('manage_hubs'), maxLines: 1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    ),
                    onPressed: () => showManageHubsSheet(context),
                  ),
                );

                if (isWide) {
                  return Row(
                    children: [
                      Expanded(child: searchField),
                      const SizedBox(width: 10),
                      if (!tracker.isSupervisorRestricted) ...[
                        manageHubsBtn,
                        const SizedBox(width: 8),
                      ],
                      addEmpBtn,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchField,
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (!tracker.isSupervisorRestricted) ...[
                          Expanded(child: manageHubsBtn),
                          const SizedBox(width: 8),
                        ],
                        Expanded(child: addEmpBtn),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),

          // Employee Count & Status Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Active Staff: ${employees.length}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Stations: ${tracker.stations.where((s) => s.employeeName != 'Unassigned').length} / ${tracker.stations.length} Assigned',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // List of Provisioned Employees
          Expanded(
            child: employees.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.badge_outlined, size: 64, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          const Text(
                            'No employees provisioned yet.',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Click the button below to add your first employee and assign them to a working station.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            ),
                            icon: const Icon(Icons.person_add),
                            label: const Text('Add First Employee'),
                            onPressed: _showAddEmployeeDialog,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    itemCount: employees.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      final emp = employees[idx];
                      final stationName = emp.assignedStationName ?? 'Unassigned';
                      final upId = emp.employeeId.toUpperCase();
                      final isSup = emp.role == 'supervisor' || upId.startsWith('SUP-');
                      final isMgr = emp.role == 'manager' || upId.startsWith('MGR-');
                      final roleLabel = isMgr ? 'Manager' : (isSup ? 'Hub Supervisor' : 'Field Operator');
                      final roleColor = isMgr ? Colors.deepPurple : (isSup ? Colors.indigo : Colors.teal);

                      return Card(
                        elevation: 1.5,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: roleColor.withOpacity(0.12),
                                    child: Text(
                                      emp.fullName.isNotEmpty ? emp.fullName[0].toUpperCase() : 'E',
                                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: roleColor),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                emp.fullName,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: roleColor.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                roleLabel,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: roleColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'ID: ${emp.employeeId}  •  ${emp.mobileNumber}',
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                        ),
                                        if (emp.email.isNotEmpty)
                                          Text(
                                            emp.email,
                                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: context.softTint(isSup || isMgr ? Colors.indigo : AppColors.info, lightAlpha: 0.08, darkAlpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: (isSup || isMgr ? Colors.indigo : AppColors.info).withOpacity(0.35)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isSup || isMgr ? Icons.hub_outlined : Icons.location_on,
                                      size: 14,
                                      color: isSup || isMgr ? (context.isDark ? const Color(0xFFA5B4FC) : Colors.indigo.shade700) : context.brandAccent,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        isMgr
                                            ? 'Scope: All Hubs & Staff'
                                            : (isSup
                                                ? '${tr('assigned_hubs_label')}: ${emp.assignedZone}'
                                                : 'Station: $stationName'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isSup || isMgr ? (context.isDark ? const Color(0xFFE0E7FF) : Colors.indigo.shade800) : context.brandAccent,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(height: 20),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      const Text('Login Password: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                      SelectableText(
                                        emp.password,
                                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: context.brandAccent),
                                      ),
                                      if (emp.isTemporaryPassword)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(color: context.softTint(AppColors.warning, lightAlpha: 0.14, darkAlpha: 0.22), borderRadius: BorderRadius.circular(4)),
                                          child: Text('Temp / First Login', style: TextStyle(fontSize: 10, color: context.isDark ? AppColors.darkWarning : Colors.amber.shade900, fontWeight: FontWeight.w600)),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      if (!tracker.isSupervisorRestricted)
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: context.isDark ? const Color(0xFFA5B4FC) : Colors.indigo.shade800,
                                            side: BorderSide(color: (context.isDark ? const Color(0xFF818CF8) : Colors.indigo.shade300)),
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(horizontal: 10),
                                          ),
                                          icon: const Icon(Icons.edit_outlined, size: 15),
                                          label: Text(tr('edit_staff'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          onPressed: () => showEditStaffSheet(context, emp),
                                        ),
                                      if (!isMgr)
                                        ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: context.surfaceVariantBg,
                                            foregroundColor: context.primaryText,
                                            elevation: 0,
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(horizontal: 10),
                                          ),
                                          icon: const Icon(Icons.swap_horiz, size: 15),
                                          label: Text(
                                            isSup ? tr('change_hubs') : tr('change_station'),
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                          ),
                                          onPressed: () => showEditStaffSheet(context, emp, focusAssignmentOnly: true),
                                        ),
                                      if (!isSup && !isMgr) ...[
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(horizontal: 10),
                                          ),
                                          icon: const Icon(Icons.schedule_rounded, size: 15),
                                          label: const Text('Shift Timings', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => ShiftAttendanceScreen(
                                                  employeeId: emp.employeeId,
                                                  employeeName: emp.fullName,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(horizontal: 10),
                                          ),
                                          icon: const Icon(Icons.timeline, size: 15),
                                          label: const Text('Work History', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          onPressed: () => _showStaffWorkHistoryModal(emp),
                                        ),
                                      ],
                                      if (!tracker.isSupervisorRestricted)
                                        IconButton(
                                          tooltip: 'Remove Staff',
                                          icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                          onPressed: () => _confirmDeleteEmployee(emp),
                                        ),
                                    ],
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
  }

  void _showStaffWorkHistoryModal(RegisteredEmployee emp) {
    String selectedPeriod = 'today';
    String? customStart;
    String? customEnd;
    List<Map<String, dynamic>>? logs;
    bool isLoading = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (isLoading && logs == null) {
            ApiService.fetchEmployeeWorkTracks(
              employeeId: emp.employeeId,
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
                          '${emp.fullName} (${emp.employeeId})',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (currentLogs.isNotEmpty)
                        IconButton(
                          tooltip: tr('export_csv'),
                          icon: const Icon(Icons.download_outlined, size: 20, color: AppColors.primary),
                          onPressed: () async {
                            final buf = StringBuffer('EntryType,CreatedAt,MachineCode,Bottles,Crates,VendorOrCash,Details\n');
                            for (final l in currentLogs) {
                              buf.writeln('"${l['entryType'] ?? ''}","${l['createdAt'] ?? ''}","${l['machineCode'] ?? ''}",${l['bottleCount'] ?? 0},${l['crateCount'] ?? 0},"${l['vendorName'] ?? ''}","${l['details'] ?? ''}"');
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
                                              '${l['createdAt'] ?? ''}',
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
          'This will revoke their mobile login credentials, unassign them from ${emp.assignedStationName ?? "their station"}, and permanently remove them from the Hostinger cloud database.',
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
                        ? 'Employee "${emp.fullName}" successfully removed.'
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
}
