import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';
import '../../core/localization/language_service.dart';
import '../../core/utils/app_helpers.dart';
import '../../data/models/onboarding_model.dart';
import '../../data/services/tracker_service.dart';
import '../../data/services/api_service.dart';
import 'credentials_success_dialog.dart';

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
          final exists = tracker.registeredEmployees.any((e) => e.employeeId == empId);
          if (!exists && empId.isNotEmpty) {
            tracker.registerNewEmployee(
              RegisteredEmployee(
                employeeId: empId,
                fullName: app['fullName'] ?? 'Staff',
                mobileNumber: app['mobileNumber'] ?? '',
                email: app['email'] ?? '',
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
    final nameCtrl = TextEditingController();
    final mobileCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final machineCodeCtrl = TextEditingController();
    final stationNameCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    bool showMachineEditor = false;
    bool isSaving = false;
    String? modalError;
    String selectedRole = 'employee';
    String selectedZone = (tracker.isSupervisorRestricted && tracker.currentHrmsZone != 'ALL')
        ? tracker.currentHrmsZone
        : 'North';
    final visibleStns = tracker.visibleStations;
    String selectedStationId = visibleStns.isNotEmpty
        ? visibleStns.first.stationId
        : (tracker.stations.isNotEmpty ? tracker.stations.first.stationId : 'STN-001');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final selectedStation = tracker.stations.firstWhere(
            (s) => s.stationId == selectedStationId,
            orElse: () => tracker.stations.first,
          );

          if (machineCodeCtrl.text.isEmpty && !showMachineEditor) {
            machineCodeCtrl.text = selectedStation.machineCode;
            stationNameCtrl.text = selectedStation.stationName;
            addressCtrl.text = selectedStation.address ?? '';
          }

          return AlertDialog(
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.person_add_alt_1, color: AppColors.primary),
                ),
                const SizedBox(width: 10),
                const Text('Add New Employee', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 500,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Admin Provisioning will auto-generate an Employee ID and temporary login password.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Full Name *',
                        hintText: 'e.g. Ramesh Kumar',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: mobileCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Mobile Number *',
                        hintText: 'e.g. 9876543210',
                        prefixIcon: Icon(Icons.phone_android_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address (Optional)',
                        hintText: 'e.g. ramesh@example.com',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'HRMS Role *',
                        prefixIcon: const Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      ),
                      items: tracker.isSupervisorRestricted
                          ? const [
                              DropdownMenuItem(value: 'employee', child: Text('Employee (Field Operator)')),
                            ]
                          : const [
                              DropdownMenuItem(value: 'employee', child: Text('Employee (Field Operator)')),
                              DropdownMenuItem(value: 'supervisor', child: Text('Supervisor (Zonal Oversight)')),
                              DropdownMenuItem(value: 'manager', child: Text('Manager (Full HRMS Control)')),
                            ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedRole = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    if (selectedRole == 'supervisor') ...[
                      DropdownButtonFormField<String>(
                        value: selectedZone,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Assign Zonal Area *',
                          prefixIcon: const Icon(Icons.map_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                        items: kZones.map((z) => DropdownMenuItem(value: z, child: Text('$z Zone'))).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedZone = val);
                        },
                      ),
                    ] else if (selectedRole == 'manager') ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.indigo.shade200),
                        ),
                        child: const Text(
                          'Manager oversees all Zonal Areas (North, South, East, West) and Supervisors.',
                          style: TextStyle(fontSize: 12, color: Colors.indigo, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Assign Station Location *',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            ),
                            icon: const Icon(Icons.add_location_alt, size: 15),
                            label: const Text('+ New Location', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            onPressed: () {
                              Navigator.pop(dialogCtx);
                              _showAddLocationDialog();
                            },
                          ),
                        ],
                      ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedStationId,
                          isExpanded: true,
                          items: tracker.stations.map((stn) {
                            final currentWorker = stn.employeeName.isNotEmpty && stn.employeeName != 'Unassigned'
                                ? ' (Current: ${stn.employeeName})'
                                : ' (Vacant)';
                            return DropdownMenuItem<String>(
                              value: stn.stationId,
                              child: Text(
                                '${stn.stationName} [${stn.machineCode}]$currentWorker',
                                style: const TextStyle(fontSize: 13),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                selectedStationId = val;
                                final st = tracker.stations.firstWhere((s) => s.stationId == val);
                                machineCodeCtrl.text = st.machineCode;
                                stationNameCtrl.text = st.stationName;
                                addressCtrl.text = st.address ?? '';
                              });
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Inline Machine Customization Toggle
                    InkWell(
                      onTap: () {
                        setDialogState(() {
                          showMachineEditor = !showMachineEditor;
                          if (showMachineEditor) {
                            machineCodeCtrl.text = selectedStation.machineCode;
                            stationNameCtrl.text = selectedStation.stationName;
                            addressCtrl.text = selectedStation.address ?? '';
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                        child: Row(
                          children: [
                            Icon(showMachineEditor ? Icons.keyboard_arrow_up : Icons.tune, size: 16, color: AppColors.primary),
                            const SizedBox(width: 6),
                            Text(
                              showMachineEditor ? 'Hide Machine Customization' : 'Customize Machine Details for this Station',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showMachineEditor) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(top: 6),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: machineCodeCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Machine Code *',
                                      hintText: 'e.g. MCH-ARN-01',
                                      prefixIcon: Icon(Icons.qr_code, size: 18),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: stationNameCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Station Name *',
                                      hintText: 'e.g. Arani Station Hub',
                                      prefixIcon: Icon(Icons.location_on, size: 18),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: addressCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Landmark / Area / Physical Address',
                                hintText: 'e.g. Near Old Bus Stand Platform 2',
                                prefixIcon: Icon(Icons.pin_drop_outlined, size: 18),
                                isDense: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ],
                    ],
                    if (modalError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade300),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                modalError!,
                                style: TextStyle(color: Colors.red.shade900, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                icon: isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline, size: 18),
                label: Text(isSaving ? 'Saving...' : 'Provision & Assign'),
                onPressed: isSaving ? null : () async {
                  final name = nameCtrl.text.trim();
                  final mobile = mobileCtrl.text.trim();
                  final email = emailCtrl.text.trim();

                  if (name.isEmpty || mobile.isEmpty) {
                    setDialogState(() => modalError = 'Please enter Full Name and Mobile Number.');
                    return;
                  }

                  final dupEmp = tracker.findDuplicateByMobile(mobile);
                  if (dupEmp != null) {
                    setDialogState(() => modalError = 'Mobile number already registered to ${dupEmp.fullName} (${dupEmp.employeeId}).');
                    return;
                  }

                  setDialogState(() {
                    modalError = null;
                    isSaving = true;
                  });

                  final targetStationName = stationNameCtrl.text.trim().isNotEmpty
                      ? stationNameCtrl.text.trim()
                      : selectedStation.stationName;
                  final targetMachineCode = machineCodeCtrl.text.trim().isNotEmpty
                      ? machineCodeCtrl.text.trim()
                      : selectedStation.machineCode;
                  final targetAddress = addressCtrl.text.trim();

                  // 1. Provision in Hostinger MySQL first so client & DB share the exact same ID
                  final apiRes = await ApiService.adminAddEmployee(
                    fullName: name,
                    mobileNumber: mobile,
                    email: email,
                    assignedStationId: selectedRole == 'employee' ? selectedStationId : '',
                    assignedStationName: selectedRole == 'supervisor'
                        ? '$selectedZone Zone'
                        : (selectedRole == 'manager' ? 'All Zones (Manager)' : targetStationName),
                    machineCode: selectedRole == 'employee' ? targetMachineCode : '',
                    address: targetAddress,
                    role: selectedRole,
                    assignedZone: selectedRole == 'manager' ? 'ALL' : selectedZone,
                  );

                  if (apiRes != null && apiRes['duplicate'] == true) {
                    if (dialogCtx.mounted) {
                      setDialogState(() {
                        isSaving = false;
                        modalError = '${apiRes['error'] ?? 'Employee with this mobile already exists.'}';
                      });
                    }
                    return;
                  }

                  final serverEmp = apiRes?['employee'] as Map<String, dynamic>?;
                  final serverEmpId = serverEmp?['employeeId']?.toString();
                  final serverTempPass = serverEmp?['temporaryPassword']?.toString();

                  // 2. Save locally using the authoritative backend ID
                  final createdEmp = tracker.addEmployeeByAdmin(
                    fullName: name,
                    mobileNumber: mobile,
                    email: email,
                    assignedStationId: selectedStationId,
                    assignedStationName: targetStationName,
                    machineCode: targetMachineCode,
                    address: targetAddress,
                    role: selectedRole,
                    assignedZone: selectedRole == 'manager' ? 'ALL' : selectedZone,
                    serverEmployeeId: serverEmpId,
                    serverTempPassword: serverTempPass,
                  );

                  // 3. Persist machine details if customized
                  if (showMachineEditor && selectedRole == 'employee') {
                    await tracker.updateStationDetails(
                      stationId: selectedStationId,
                      stationName: targetStationName,
                      machineCode: targetMachineCode,
                      address: targetAddress,
                      employeeId: createdEmp.employeeId,
                      employeeName: name,
                    );
                  }

                  await tracker.syncWithCloud();
                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  if (mounted) setState(() {});

                  if (apiRes != null && apiRes['success'] == true && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Employee $name (${createdEmp.employeeId}) saved to Hostinger MySQL!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }

                  if (mounted) _showCredentialsDialog(createdEmp);
                },
              ),
            ],
          );
        },
      ),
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
              child: LanguageToggleButton(isCompact: true),
            ),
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
            color: Colors.blue.shade50,
            child: Row(
              children: [
                const Icon(Icons.admin_panel_settings, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Admin Direct Provisioning: Add employees, assign working stations, generate login credentials, or add new station locations to the fleet.',
                    style: TextStyle(fontSize: 13, color: Colors.blue.shade900),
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
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    isDense: true,
                  ),
                  onChanged: (val) => setState(() => _search = val),
                );
                final addEmpBtn = SizedBox(
                  height: 42,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 42),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    icon: const Icon(Icons.person_add, size: 17),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tr('add_employee'), maxLines: 1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    onPressed: _showAddEmployeeDialog,
                  ),
                );

                if (isWide) {
                  return Row(
                    children: [
                      Expanded(child: searchField),
                      const SizedBox(width: 10),
                      addEmpBtn,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchField,
                    const SizedBox(height: 10),
                    addEmpBtn,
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
                                    backgroundColor: AppColors.primary.withOpacity(0.12),
                                    child: Text(
                                      emp.fullName.isNotEmpty ? emp.fullName[0].toUpperCase() : 'E',
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary),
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
                                                color: Colors.green.shade100,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'ACTIVE',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green.shade900,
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
                                  color: Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.blue.shade200),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.location_on, size: 14, color: AppColors.primary),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Station: $stationName',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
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
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.blueAccent),
                                      ),
                                      if (emp.isTemporaryPassword)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(4)),
                                          child: Text('Temp / First Login', style: TextStyle(fontSize: 10, color: Colors.amber.shade900, fontWeight: FontWeight.w600)),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.grey.shade100,
                                            foregroundColor: Colors.black87,
                                            elevation: 0,
                                            minimumSize: const Size(0, 36),
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                          ),
                                          icon: const Icon(Icons.swap_horiz, size: 15),
                                          label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Reassign', style: TextStyle(fontSize: 12))),
                                          onPressed: () {
                                            _showReassignDialog(emp);
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 36),
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                          ),
                                          icon: const Icon(Icons.timeline, size: 15),
                                          label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Work History', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                                          onPressed: () => _showStaffWorkHistoryModal(emp),
                                        ),
                                      ),
                                      if (!tracker.isSupervisorRestricted) ...[
                                        const SizedBox(width: 4),
                                        IconButton(
                                          tooltip: 'Remove Staff',
                                          icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                          onPressed: () => _confirmDeleteEmployee(emp),
                                        ),
                                      ],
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
          final currentLogs = logs ?? [];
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
                                          Text('${l['vendorName']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.black87)),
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

  void _showReassignDialog(RegisteredEmployee emp) {
    String targetStationId = emp.assignedStationId ?? (tracker.stations.isNotEmpty ? tracker.stations.first.stationId : 'STN-001');

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Reassign ${emp.fullName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select new working station location:'),
              const SizedBox(height: 12),
              DropdownButton<String>(
                value: targetStationId,
                isExpanded: true,
                items: tracker.stations.map((stn) {
                  final isCurrent = stn.stationId == emp.assignedStationId;
                  return DropdownMenuItem<String>(
                    value: stn.stationId,
                    child: Text(
                      isCurrent ? '${stn.stationName} (Current)' : stn.stationName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                        color: isCurrent ? Colors.grey.shade600 : Colors.black87,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() => targetStationId = val);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final stn = tracker.stations.firstWhere((s) => s.stationId == targetStationId);
                Navigator.pop(dialogCtx);

                // Use tracker.updateStationDetails so previous station & local prefs overrides are cleared 1-to-1
                await tracker.updateStationDetails(
                  stationId: targetStationId,
                  stationName: stn.stationName,
                  machineCode: stn.machineCode,
                  address: stn.address,
                  employeeId: emp.employeeId,
                  employeeName: emp.fullName,
                );
                tracker.assignEmployeeToStation(
                  empId: emp.employeeId,
                  empName: emp.fullName,
                  stationId: targetStationId,
                );

                await tracker.syncWithCloud();
                if (mounted) setState(() {});

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${emp.fullName} reassigned to ${stn.stationName} (Previous location cleared)'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: const Text('Reassign'),
            ),
          ],
        ),
      ),
    );
  }
}
