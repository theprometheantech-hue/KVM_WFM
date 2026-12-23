import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/localization/language_service.dart';
import '../data/models/onboarding_model.dart';
import '../data/services/tracker_service.dart';
import 'manage_hubs_sheet.dart';

Future<void> showEditStaffSheet(
  BuildContext context,
  RegisteredEmployee emp, {
  bool focusAssignmentOnly = false,
}) async {
  final tracker = TrackerService();
  final nameCtrl = TextEditingController(text: emp.fullName);
  final mobileCtrl = TextEditingController(text: emp.mobileNumber);
  final emailCtrl = TextEditingController(text: emp.email);

  final upId = emp.employeeId.toUpperCase();
  String selectedRole = emp.role.isNotEmpty
      ? emp.role
      : (upId.startsWith('MGR-') ? 'manager' : (upId.startsWith('SUP-') ? 'supervisor' : 'employee'));
  String selectedStationId = emp.assignedStationId ?? '';
  final Set<String> selectedHubs = emp.assignedHubsList.toSet();
  if (selectedRole == 'supervisor' && selectedHubs.isEmpty && tracker.hubNames.isNotEmpty) {
    selectedHubs.add(tracker.hubNames.first);
  }

  String? modalError;
  bool isSaving = false;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (modalCtx, setModalState) {
        final hubOptions = tracker.hubNames;
        final stationOptions = tracker.stations;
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
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(10)),
                    child: Icon(
                      focusAssignmentOnly ? Icons.swap_horiz_rounded : Icons.manage_accounts_rounded,
                      color: Colors.indigo.shade700,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          focusAssignmentOnly
                              ? (selectedRole == 'supervisor' ? tr('change_hubs') : tr('change_station'))
                              : tr('edit_staff'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        Text(
                          '${emp.fullName} • ${emp.employeeId}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          overflow: TextOverflow.ellipsis,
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
                      if (!focusAssignmentOnly) ...[
                        TextField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            labelText: tr('full_name_label'),
                            prefixIcon: const Icon(Icons.badge_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: mobileCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: tr('mobile_number_label'),
                            prefixIcon: const Icon(Icons.phone_android),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: tr('email_optional_label'),
                            prefixIcon: const Icon(Icons.email_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (!tracker.isSupervisorRestricted)
                          DropdownButtonFormField<String>(
                            value: selectedRole,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: tr('hrms_role_label'),
                              prefixIcon: const Icon(Icons.security_outlined),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'employee', child: Text('Employee (Field Operator)')),
                              DropdownMenuItem(value: 'supervisor', child: Text('Supervisor (Multi-Hub Oversight)')),
                              DropdownMenuItem(value: 'manager', child: Text('Manager (Full HRMS Control)')),
                            ],
                            onChanged: isSaving
                                ? null
                                : (val) {
                                    if (val != null) {
                                      setModalState(() {
                                        selectedRole = val;
                                        if (val == 'supervisor' && selectedHubs.isEmpty && hubOptions.isNotEmpty) {
                                          selectedHubs.add(hubOptions.first);
                                        }
                                      });
                                    }
                                  },
                          ),
                        const SizedBox(height: 14),
                      ],
                      if (selectedRole == 'supervisor') ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${tr('assigned_hubs_label')} * (Select 1 or more)',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
                            for (final hub in hubOptions)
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
                      ] else if (selectedRole == 'manager') ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.softTint(Colors.indigo, lightAlpha: 0.08, darkAlpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.indigo.withOpacity(0.35)),
                          ),
                          child: Text(
                            'Manager role automatically oversees ALL Hubs, Supervisors, Stations & Leave approvals.',
                            style: TextStyle(fontSize: 12, color: context.isDark ? const Color(0xFFE0E7FF) : Colors.indigo, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ] else ...[
                        Text(tr('assign_station_label'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: stationOptions.any((s) => s.stationId == selectedStationId) ? selectedStationId : '',
                          isExpanded: true,
                          decoration: const InputDecoration(prefixIcon: Icon(Icons.location_on_outlined)),
                          items: [
                            const DropdownMenuItem<String>(value: '', child: Text('Unassigned (No Active Station)')),
                            ...stationOptions.map((s) {
                              return DropdownMenuItem<String>(
                                value: s.stationId,
                                child: Text('${s.stationName} [${s.machineCode}] • ${s.zone}'),
                              );
                            }),
                          ],
                          onChanged: isSaving
                              ? null
                              : (val) {
                                  if (val != null) setModalState(() => selectedStationId = val);
                                },
                        ),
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
                          child: Text(modalError!, style: TextStyle(color: Colors.red.shade900, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: isSaving
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.check_circle_outline),
                          label: Text(isSaving ? 'Saving...' : 'Save Staff Changes', style: const TextStyle(fontWeight: FontWeight.bold)),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final cleanName = nameCtrl.text.trim();
                                  final cleanMobile = mobileCtrl.text.trim();
                                  final cleanEmail = emailCtrl.text.trim();
                                  if (cleanName.isEmpty || cleanMobile.isEmpty) {
                                    setModalState(() => modalError = 'Full Name and Mobile Number are required.');
                                    return;
                                  }
                                  if (selectedRole == 'supervisor' && selectedHubs.isEmpty) {
                                    setModalState(() => modalError = 'Please select at least 1 Hub / Area for this Supervisor.');
                                    return;
                                  }
                                  setModalState(() {
                                    isSaving = true;
                                    modalError = null;
                                  });

                                  final stn = stationOptions.where((s) => s.stationId == selectedStationId).firstOrNull;
                                  final zonePayload = selectedRole == 'supervisor'
                                      ? selectedHubs.join(', ')
                                      : (selectedRole == 'manager' ? 'ALL' : (stn?.zone ?? 'North'));

                                  final res = await tracker.updateEmployeeProfile(
                                    employeeId: emp.employeeId,
                                    fullName: cleanName,
                                    mobileNumber: cleanMobile,
                                    email: cleanEmail,
                                    role: selectedRole,
                                    assignedStationId: selectedRole == 'employee' ? selectedStationId : '',
                                    assignedStationName: selectedRole == 'employee' ? (stn?.stationName ?? 'Unassigned') : 'Hubs: $zonePayload',
                                    assignedZone: zonePayload,
                                  );
                                  if (!ctx.mounted) return;
                                  if (res['success'] == true) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Updated $cleanName cleanly!'), backgroundColor: AppColors.success),
                                    );
                                  } else {
                                    setModalState(() {
                                      isSaving = false;
                                      modalError = res['error']?.toString() ?? 'Could not save changes.';
                                    });
                                  }
                                },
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
