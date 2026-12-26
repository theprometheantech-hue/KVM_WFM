import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/localization/language_service.dart';
import '../../core/utils/app_helpers.dart';
import '../../data/models/onboarding_model.dart';
import '../../data/services/api_service.dart';
import '../../data/services/tracker_service.dart';
import 'manage_hubs_sheet.dart';

/// Shared full-width bottom sheet for provisioning a new Employee, Supervisor, or Manager.
Future<void> showAddEmployeeSheet({
  required BuildContext context,
  required TrackerService tracker,
  String? preselectedStationId,
  required void Function(RegisteredEmployee createdEmp) onCreated,
}) async {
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
  final List<String> availableHubs = tracker.hubNames;
  final Set<String> selectedHubs = {
    (tracker.isSupervisorRestricted && tracker.supervisorHubs.isNotEmpty)
        ? tracker.supervisorHubs.first
        : (availableHubs.isNotEmpty ? availableHubs.first : 'North'),
  };

  final availableStations = tracker.visibleStations.isNotEmpty ? tracker.visibleStations : tracker.stations;
  String selectedStationId = preselectedStationId ??
      (availableStations.isNotEmpty ? availableStations.first.stationId : 'STN-001');

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (modalCtx, setModalState) {
        final selectedStation = availableStations.firstWhere(
          (s) => s.stationId == selectedStationId,
          orElse: () => availableStations.first,
        );

        if (machineCodeCtrl.text.isEmpty && !showMachineEditor) {
          machineCodeCtrl.text = selectedStation.machineCode;
          stationNameCtrl.text = selectedStation.stationName;
          addressCtrl.text = selectedStation.address ?? '';
        }

        return Container(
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
            maxHeight: MediaQuery.of(context).size.height * 0.90,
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
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.person_add_alt_1, color: Colors.green.shade700, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('add_new_employee_title'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        Text(
                          tr('provision_credentials_sub'),
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: nameCtrl,
                        autofocus: true,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: tr('full_name_label'),
                          hintText: 'e.g. Ramesh Kumar',
                          prefixIcon: const Icon(Icons.badge_outlined, color: Colors.green),
                          filled: true,
                          fillColor: Colors.green.shade50.withOpacity(0.3),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: mobileCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: tr('mobile_number_label'),
                          hintText: 'e.g. 9876543210',
                          prefixIcon: const Icon(Icons.phone_android_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: tr('email_optional_label'),
                          hintText: 'e.g. ramesh@example.com',
                          prefixIcon: const Icon(Icons.email_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: selectedRole,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: tr('hrms_role_label'),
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
                                DropdownMenuItem(value: 'hr', child: Text('HR (Attendance & Leave)')),
                                DropdownMenuItem(value: 'accounts', child: Text('Accounts (Cash & Audit)')),
                              ],
                        onChanged: isSaving
                            ? null
                            : (val) {
                                if (val != null) setModalState(() => selectedRole = val);
                              },
                      ),
                      const SizedBox(height: 14),
                      if (selectedRole == 'supervisor') ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${tr('assigned_hubs_label')} * (Select 1 or more)',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            if (!tracker.isSupervisorRestricted)
                              TextButton.icon(
                                icon: const Icon(Icons.tune_rounded, size: 15),
                                label: Text(tr('manage_hubs'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                onPressed: () async {
                                  await showManageHubsSheet(context);
                                  setModalState(() {});
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final hub in tracker.hubNames)
                              FilterChip(
                                label: Text(hub, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                selected: selectedHubs.any((h) => h.toLowerCase() == hub.toLowerCase()),
                                selectedColor: Colors.indigo.shade100,
                                checkmarkColor: Colors.indigo.shade900,
                                onSelected: isSaving
                                    ? null
                                    : (checked) {
                                        setModalState(() {
                                          if (checked) {
                                            selectedHubs.add(hub);
                                          } else {
                                            selectedHubs.removeWhere((h) => h.toLowerCase() == hub.toLowerCase());
                                          }
                                        });
                                      },
                              ),
                          ],
                        ),
                      ] else if (selectedRole == 'manager' || selectedRole == 'hr' || selectedRole == 'accounts') ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.indigo.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.indigo.shade200),
                          ),
                          child: Text(
                            selectedRole == 'hr'
                                ? 'HR oversees employee onboarding, attendance, and leave approvals across all hubs.'
                                : (selectedRole == 'accounts'
                                    ? 'Accounts oversees cash reconciliation, audits, and financial ledgers across all hubs.'
                                    : 'Manager oversees all operational Hubs / Areas and Supervisors.'),
                            style: const TextStyle(fontSize: 12, color: Colors.indigo, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ] else ...[
                        Text(
                          tr('assign_station_label'),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
                              value: availableStations.any((s) => s.stationId == selectedStationId)
                                  ? selectedStationId
                                  : availableStations.first.stationId,
                              isExpanded: true,
                              items: availableStations.map((stn) {
                                final isVacant = stn.employeeName == 'Unassigned' || stn.employeeName.isEmpty;
                                return DropdownMenuItem<String>(
                                  value: stn.stationId,
                                  child: Text(
                                    '${stn.stationName} [${stn.machineCode}] (${isVacant ? 'Vacant' : stn.employeeName})',
                                    style: const TextStyle(fontSize: 13),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: isSaving
                                  ? null
                                  : (val) {
                                      if (val != null) {
                                        setModalState(() {
                                          selectedStationId = val;
                                          final stn = availableStations.firstWhere((s) => s.stationId == val);
                                          machineCodeCtrl.text = stn.machineCode;
                                          stationNameCtrl.text = stn.stationName;
                                          addressCtrl.text = stn.address ?? '';
                                        });
                                      }
                                    },
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: isSaving ? null : () => setModalState(() => showMachineEditor = !showMachineEditor),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(showMachineEditor ? Icons.keyboard_arrow_up : Icons.tune, size: 18, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    showMachineEditor ? tr('hide_machine_btn') : tr('customize_machine_btn'),
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (showMachineEditor) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(top: 10),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50.withOpacity(0.4),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Column(
                              children: [
                                TextField(
                                  controller: machineCodeCtrl,
                                  decoration: InputDecoration(
                                    labelText: tr('machine_code_label'),
                                    prefixIcon: const Icon(Icons.qr_code, size: 18),
                                    isDense: true,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: stationNameCtrl,
                                  decoration: InputDecoration(
                                    labelText: tr('station_name_label'),
                                    prefixIcon: const Icon(Icons.location_on, size: 18),
                                    isDense: true,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: addressCtrl,
                                  decoration: InputDecoration(
                                    labelText: tr('address_label'),
                                    prefixIcon: const Icon(Icons.pin_drop_outlined, size: 18),
                                    isDense: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                      if (modalError != null) ...[
                        const SizedBox(height: 14),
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
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade700,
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
                            isSaving ? 'Provisioning & Saving...' : tr('provision_and_assign_btn'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final name = nameCtrl.text.trim();
                                  final mobile = mobileCtrl.text.trim();
                                  final email = emailCtrl.text.trim();

                                  if (name.isEmpty || mobile.isEmpty) {
                                    setModalState(() => modalError = 'Please enter Full Name and Mobile Number.');
                                    return;
                                  }

                                  final dupMobile = tracker.findDuplicateByMobile(mobile);
                                  if (dupMobile != null) {
                                    setModalState(() => modalError =
                                        'Mobile number already registered to ${dupMobile.fullName} (${dupMobile.employeeId}).');
                                    return;
                                  }

                                  if (email.isNotEmpty) {
                                    final dupEmail = tracker.findDuplicateByEmail(email);
                                    if (dupEmail != null) {
                                      setModalState(() => modalError =
                                          'Email already registered to ${dupEmail.fullName} (${dupEmail.employeeId}).');
                                      return;
                                    }
                                  }

                                  if (selectedRole == 'supervisor' && selectedHubs.isEmpty) {
                                    setModalState(() => modalError = 'Please select at least 1 Hub / Area for this Supervisor.');
                                    return;
                                  }

                                  setModalState(() {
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
                                  final multiHubString = selectedHubs.join(', ');

                                  final apiRes = await ApiService.adminAddEmployee(
                                    fullName: name,
                                    mobileNumber: mobile,
                                    email: email,
                                    assignedStationId: selectedRole == 'employee' ? selectedStationId : '',
                                    assignedStationName: selectedRole == 'supervisor'
                                        ? 'Hubs: $multiHubString'
                                        : ((selectedRole == 'manager' || selectedRole == 'hr' || selectedRole == 'accounts')
                                            ? 'All Hubs (${selectedRole.toUpperCase()})'
                                            : targetStationName),
                                    machineCode: selectedRole == 'employee' ? targetMachineCode : '',
                                    address: targetAddress,
                                    role: selectedRole,
                                    assignedZone: (selectedRole == 'manager' || selectedRole == 'hr' || selectedRole == 'accounts')
                                        ? 'ALL'
                                        : (selectedRole == 'supervisor' ? multiHubString : selectedStation.zone),
                                  );

                                  if (apiRes != null && apiRes['duplicate'] == true) {
                                    if (ctx.mounted) {
                                      setModalState(() {
                                        isSaving = false;
                                        modalError =
                                            '${apiRes['error'] ?? 'Employee with this mobile or email already exists.'}';
                                      });
                                    }
                                    return;
                                  }

                                  final serverEmp = apiRes?['employee'] as Map<String, dynamic>?;
                                  final serverEmpId = serverEmp?['employeeId']?.toString();
                                  final serverTempPass = serverEmp?['temporaryPassword']?.toString();

                                  final createdEmp = tracker.addEmployeeByAdmin(
                                    fullName: name,
                                    mobileNumber: mobile,
                                    email: email,
                                    assignedStationId: selectedRole == 'employee' ? selectedStationId : '',
                                    assignedStationName: selectedRole == 'supervisor'
                                        ? 'Hubs: $multiHubString'
                                        : ((selectedRole == 'manager' || selectedRole == 'hr' || selectedRole == 'accounts')
                                            ? 'All Hubs (${selectedRole.toUpperCase()})'
                                            : targetStationName),
                                    machineCode: selectedRole == 'employee' ? targetMachineCode : '',
                                    address: targetAddress,
                                    role: selectedRole,
                                    assignedZone: (selectedRole == 'manager' || selectedRole == 'hr' || selectedRole == 'accounts')
                                        ? 'ALL'
                                        : (selectedRole == 'supervisor' ? multiHubString : selectedStation.zone),
                                    serverEmployeeId: serverEmpId,
                                    serverTempPassword: serverTempPass,
                                  );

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
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  onCreated(createdEmp);
                                },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: isSaving ? null : () => Navigator.pop(ctx),
                          child: Text(tr('cancel'), style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
