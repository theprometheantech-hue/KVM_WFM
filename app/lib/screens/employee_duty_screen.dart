import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_service.dart';
import '../../core/localization/language_service.dart';
import '../../core/utils/app_helpers.dart';
import '../../core/widgets/cinematic_ui.dart';
import '../../data/services/tracker_service.dart';
import '../../data/services/api_service.dart';
import '../../data/models/onboarding_model.dart';
import '../../data/models/cash_exchange_model.dart';
import '../../data/models/duty_feed_entry.dart';
import 'leave_management_sheet.dart';
import 'login_screen.dart';
import 'shift_attendance_screen.dart';
import 'supervisor_monitor_screen.dart';
import 'truck_gate_pass_dialog.dart';

class EmployeeDutyScreen extends StatefulWidget {
  const EmployeeDutyScreen({super.key});

  @override
  State<EmployeeDutyScreen> createState() => _EmployeeDutyScreenState();
}

class _EmployeeDutyScreenState extends State<EmployeeDutyScreen> with WidgetsBindingObserver {
  final tracker = TrackerService();
  final _receivedCtrl = TextEditingController();
  final _packedBottlesCtrl = TextEditingController();
  final _packedCratesCtrl = TextEditingController(text: '4');
  final _driverCtrl = TextEditingController();
  String _selectedVendor = 'EcoRecycle Solutions Ltd.';

  // Truck Loading Controllers
  final _truckPackagesCtrl = TextEditingController(text: '10');
  final _truckBottlesCtrl = TextEditingController(text: '240');
  final _truckPlateCtrl = TextEditingController();
  final _truckDriverNameCtrl = TextEditingController();
  final _truckDriverMobileCtrl = TextEditingController();
  String _selectedTruckVendor = 'EcoRecycle Solutions Ltd.';

  // Machine Fault Controllers
  final _faultNotesCtrl = TextEditingController();
  String _selectedFaultType = 'Sensor Jam';
  String? _faultPhotoName;
  final List<String> _faultOptions = [
    'Sensor Jam',
    'Bin Full / Stuck',
    'Cash Dispenser Error',
    'Power / Display Issue',
    'Other',
  ];

  final List<String> _vendorOptions = [
    'EcoRecycle Solutions Ltd.',
    'Distributor Bottle Reclamation Hub',
    'Pacific Glass & Metal Logistics',
    'Direct Brewery Return Depot',
  ];

  final _damagedCtrl = TextEditingController();
  final _damageNotesCtrl = TextEditingController();
  String _selectedDamageReason = 'Crushed / Broken';
  final List<String> _damageReasons = [
    'Crushed / Broken',
    'Contaminated / Dirty',
    'Cap / Label Rejected',
    'Other',
  ];
  Timer? _twelveHourTimer;
  Timer? _gpsPingTimer;
  Timer? _geofenceTimer;
  int _outsideRadiusHits = 0;
  bool _geofenceCheckoutTriggered = false;
  bool _startupChecksDone = false;
  bool _isLocating = false;

  // Customer Feedback & Complaints Controllers (v1.2.0)
  String _feedbackType = 'COMPLAINT';
  String _feedbackCategory = 'Cash Not Dispensed';
  String _feedbackSeverity = 'MEDIUM';
  final _custNameCtrl = TextEditingController();
  final _custMobileCtrl = TextEditingController();
  final _feedbackNotesCtrl = TextEditingController();
  bool _submittingFeedback = false;

  Future<Position?> _captureCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
    } catch (e) {
      debugPrint('[GPS] Location capture skipped: $e');
      return null;
    }
  }

  Future<void> _handleCheckIn() async {
    if (tracker.hasApprovedLeaveToday(tracker.activeEmployeeId)) {
      final overrideLeave = await showDialog<bool>(
        context: context,
        builder: (dCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Row(
            children: [
              Icon(Icons.event_available, color: Colors.orange),
              SizedBox(width: 8),
              Expanded(child: Text('Leave Scheduled Today', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            ],
          ),
          content: const Text(
            'You have an Approved Leave covering today. Do you still want to start your shift at the station?',
            style: TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx, false), child: Text(tr('cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(dCtx, true),
              child: const Text('Yes, Check In'),
            ),
          ],
        ),
      );
      if (overrideLeave != true) return;
    }

    setState(() => _isLocating = true);
    String? selfieBase64;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 45,
        maxWidth: 480,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        selfieBase64 = base64Encode(bytes);
      }
    } catch (_) {
      // Camera unavailable (e.g. web desktop); proceed with GPS verification
    }

    final pos = await _captureCurrentLocation();
    final res = await tracker.checkInEmployeeWithLocation(
      isPresent: true,
      latitude: pos?.latitude,
      longitude: pos?.longitude,
      address: tracker.activeStation.stationName,
      selfieBase64: selfieBase64,
    );
    if (mounted) {
      setState(() => _isLocating = false);
      if (res['geofenceBlocked'] == true) {
        await showDialog<void>(
          context: context,
          builder: (gCtx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: const Row(
              children: [
                Icon(Icons.location_off_rounded, color: AppColors.error),
                SizedBox(width: 8),
                Expanded(child: Text('Outside Station Geofence', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
              ],
            ),
            content: Text(
              '${res['error'] ?? 'You are outside the allowed station radius.'}\nPlease move closer to ${tracker.activeStation.stationName} and try again.',
              style: const TextStyle(fontSize: 13),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(gCtx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }
      final gpsNote = pos != null ? ' • GPS Verified' : '';
      final selfieNote = selfieBase64 != null ? ' • Selfie' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Shift Check-In confirmed at ${tracker.activeStation.lastCheckinAt ?? 'now'} (${tracker.activeStation.stationName}$gpsNote$selfieNote).',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _handleCheckOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.orange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tr('shift_checkout_warning_title'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(tr('shift_checkout_warning_body'), style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('shift_check_out')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final pos = await _captureCurrentLocation();
    if (pos != null) {
      await tracker.sendOperatorGpsPing(
        latitude: pos.latitude,
        longitude: pos.longitude,
        eventType: 'CHECKOUT',
      );
    }
    await tracker.checkInEmployeeWithLocation(
      isPresent: false,
      latitude: pos?.latitude,
      longitude: pos?.longitude,
    );
    await tracker.clearLoginSession();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Shift ended & checked out. Logged out safely.'),
        backgroundColor: Colors.blueGrey,
      ),
    );
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const SimpleLoginScreen()),
      (route) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    tracker.addListener(_onTrackerUpdate);
    LanguageService().addListener(_onTrackerUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _runShiftStartupChecks());
    _twelveHourTimer = Timer.periodic(const Duration(minutes: 5), (_) async {
      final autoLoggedOut = await tracker.check12HourAutoCheckout();
      if (autoLoggedOut && mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const SimpleLoginScreen()),
          (route) => false,
        );
      }
    });
    _gpsPingTimer = Timer.periodic(const Duration(minutes: 15), (_) async {
      if (tracker.activeStation.isPresent && tracker.currentHrmsRole == 'employee') {
        final pos = await _captureCurrentLocation();
        if (pos != null) {
          await tracker.sendOperatorGpsPing(
            latitude: pos.latitude,
            longitude: pos.longitude,
            eventType: 'PING',
          );
        } else {
          await ApiService.reportGpsAlert(
            employeeId: tracker.activeEmployeeId,
            employeeName: tracker.activeEmployeeName,
            stationId: tracker.activeStation.stationId,
            zone: tracker.activeStation.zone,
            alertType: 'GPS_OFF',
          );
        }
      }
    });
    _geofenceTimer = Timer.periodic(const Duration(minutes: 3), (_) => _checkPost10pmGeofence());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPost10pmGeofence();
    }
  }

  Future<void> _checkPost10pmGeofence() async {
    if (_geofenceCheckoutTriggered || !mounted) return;
    if (tracker.currentHrmsRole != 'employee' || !tracker.activeStation.isPresent) {
      _outsideRadiusHits = 0;
      return;
    }

    final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    if (nowIst.hour < 22) {
      _outsideRadiusHits = 0;
      return;
    }

    final stn = tracker.activeStation;
    if (stn.checkinLatitude == null || stn.checkinLongitude == null) return;

    final pos = await _captureCurrentLocation();
    if (pos == null || !mounted) return;

    final distanceMeters = Geolocator.distanceBetween(
      stn.checkinLatitude!,
      stn.checkinLongitude!,
      pos.latitude,
      pos.longitude,
    );

    if (distanceMeters > 1000.0) {
      _outsideRadiusHits++;
      if (_outsideRadiusHits >= 2) {
        _geofenceCheckoutTriggered = true;
        await tracker.checkInEmployeeWithLocation(
          isPresent: false,
          statusOverride: 'AUTO_GEOFENCE_1KM',
          latitude: pos.latitude,
          longitude: pos.longitude,
        );
        await tracker.clearLoginSession();
        if (!mounted) return;
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.location_off_rounded, color: Colors.deepPurple),
                SizedBox(width: 8),
                Expanded(child: Text('Shift Auto-Ended (>1 km after 10 PM)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold))),
              ],
            ),
            content: Text(
              'You moved ${(distanceMeters / 1000).toStringAsFixed(2)} km away from ${stn.stationName} after 10:00 PM IST. '
              'Your shift has been automatically checked out and logged.',
              style: const TextStyle(fontSize: 13),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const SimpleLoginScreen()),
          (route) => false,
        );
      }
    } else {
      _outsideRadiusHits = 0;
    }
  }

  Future<void> _runShiftStartupChecks() async {
    if (_startupChecksDone || !mounted) return;
    _startupChecksDone = true;

    // Hard guard: Supervisors & Managers never run Field Operator Shift Check-In prompts
    final hrmsRole = tracker.currentHrmsRole;
    final upId = tracker.activeEmployeeId.toUpperCase();
    if (hrmsRole == 'supervisor' || hrmsRole == 'manager' || hrmsRole == 'admin' ||
        upId.startsWith('SUP-') || upId.startsWith('MGR-') || upId == 'ADMIN-01') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const SupervisorMonitorScreen()),
        );
      });
      return;
    }

    try {
      await tracker.syncWithCloud().timeout(const Duration(seconds: 6));
      await tracker.syncTodayStationDutyLogs().timeout(const Duration(seconds: 5));
    } catch (_) {}
    if (!mounted) return;

    // 1. Check 12-hour auto-checkout limit
    final autoLoggedOut = await tracker.check12HourAutoCheckout();
    if (autoLoggedOut && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('12-hour shift limit reached. Auto checked out & logged out.'),
          backgroundColor: Colors.orange,
        ),
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SimpleLoginScreen()),
        (route) => false,
      );
      return;
    }

    // 2. Show next-day missed check-out warning if flagged
    final currentEmp = tracker.registeredEmployees.where((e) => e.employeeId == tracker.activeEmployeeId).firstOrNull;
    if (currentEmp != null && currentEmp.missedCheckoutWarning && mounted) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.redAccent),
              SizedBox(width: 8),
              Expanded(child: Text('Missed Shift Check-Out Warning', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            ],
          ),
          content: Text(
            'You missed tapping Shift Check-Out on your previous shift'
            '${currentEmp.lastMissedCheckoutAt != null ? ' (${currentEmp.lastMissedCheckoutAt})' : ''}. '
            'Your shift was auto-closed after 12 hours and reported to your Supervisor & Manager. Please remember to check out before leaving.',
            style: const TextStyle(fontSize: 13),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('I Understand'),
            ),
          ],
        ),
      );
      await ApiService.ackMissedCheckoutWarning(currentEmp.employeeId);
    }

    // 3. Prompt Shift Check-In confirmation ONLY once on first login of the day (unless already on Approved Leave)
    if (!tracker.isStationCheckedInToday(tracker.activeStation) &&
        !tracker.hasApprovedLeaveToday(tracker.activeEmployeeId) &&
        mounted) {
      final shouldPrompt = await tracker.shouldShowTodayCheckInPrompt(tracker.activeEmployeeId);
      if (shouldPrompt && mounted) {
        final action = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('shift_checkin_prompt_title'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: Text(
              'Station: ${tracker.activeStation.stationName} (${tracker.activeStation.machineCode})\n\n'
              'Please confirm Check-In ONLY if you are at the station to start work today. '
              'If you are taking leave today, choose "Apply Leave Instead".',
              style: const TextStyle(fontSize: 13),
            ),
            actionsAlignment: MainAxisAlignment.spaceBetween,
            actions: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: Text(tr('confirm_check_in')),
                    onPressed: () => Navigator.pop(ctx, 'CHECKIN'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary),
                    icon: const Icon(Icons.event_note_rounded, size: 18),
                    label: Text(tr('apply_leave_instead')),
                    onPressed: () => Navigator.pop(ctx, 'LEAVE'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, 'LATER'),
                    child: Text(tr('later_btn')),
                  ),
                ],
              ),
            ],
          ),
        );
        if (action != null) {
          await tracker.markTodayCheckInPromptShown(tracker.activeEmployeeId);
        }
        if (action == 'CHECKIN' && mounted) {
          await _handleCheckIn();
        } else if (action == 'LEAVE' && mounted) {
          await showLeaveManagementSheet(context, defaultToday: true);
        }
      }
    }
  }

  void _onTrackerUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _twelveHourTimer?.cancel();
    _gpsPingTimer?.cancel();
    _geofenceTimer?.cancel();
    tracker.removeListener(_onTrackerUpdate);
    LanguageService().removeListener(_onTrackerUpdate);
    _receivedCtrl.dispose();
    _packedBottlesCtrl.dispose();
    _packedCratesCtrl.dispose();
    _driverCtrl.dispose();
    _truckPackagesCtrl.dispose();
    _truckBottlesCtrl.dispose();
    _truckPlateCtrl.dispose();
    _truckDriverNameCtrl.dispose();
    _truckDriverMobileCtrl.dispose();
    _damagedCtrl.dispose();
    _damageNotesCtrl.dispose();
    _custNameCtrl.dispose();
    _custMobileCtrl.dispose();
    _feedbackNotesCtrl.dispose();
    super.dispose();
  }

  void _submitReceived() {
    final count = int.tryParse(_receivedCtrl.text) ?? 0;
    if (count <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid bottle count received.')),
      );
      return;
    }
    tracker.addBottlesReceived(count);
    _receivedCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Updated: +$count customer bottles received! Admin can see this now.'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _submitPacked() {
    final bottles = int.tryParse(_packedBottlesCtrl.text) ?? 0;
    final crates = int.tryParse(_packedCratesCtrl.text) ?? 1;
    if (bottles <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter valid collected bottle count.')),
      );
      return;
    }
    tracker.addBottlesPacked(
      bottles,
      crates,
      vendor: _selectedVendor,
      driver: _driverCtrl.text.isEmpty ? 'Scheduled Vendor Truck' : _driverCtrl.text,
    );
    _packedBottlesCtrl.clear();
    _packedCratesCtrl.text = '4';
    _driverCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Updated: Collected $bottles bottles packed in $crates crates for $_selectedVendor!'),
        backgroundColor: AppColors.warning,
      ),
    );
  }

  void _submitTruckLoading() {
    if (_truckPlateCtrl.text.isEmpty || _truckDriverNameCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Truck Plate Number and Driver Name.')),
      );
      return;
    }

    final packages = int.tryParse(_truckPackagesCtrl.text) ?? 1;
    final bottles = int.tryParse(_truckBottlesCtrl.text) ?? 24;
    final stn = tracker.activeStation;

    final record = TruckLoadingRecord(
      loadingId: 'TRK-LOAD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      stationId: stn.stationId,
      machineCode: stn.machineCode,
      employeeName: stn.employeeName,
      employeeId: stn.employeeId,
      vendorName: _selectedTruckVendor,
      packagesCount: packages,
      totalBottlesLoaded: bottles,
      truckVehicleNumber: _truckPlateCtrl.text.trim(),
      driverName: _truckDriverNameCtrl.text.trim(),
      driverMobile: _truckDriverMobileCtrl.text.trim(),
      timestamp: TimeOfDay.now().format(context),
    );

    tracker.recordTruckLoading(record);

    _truckPlateCtrl.clear();
    _truckDriverNameCtrl.clear();
    _truckDriverMobileCtrl.clear();

    // Show Printable / Shareable Digital Gate Pass
    showDialog(
      context: context,
      builder: (ctx) => TruckGatePassDialog(record: record),
    );
  }

  void _showCashPayoutModal() {
    final bottlesCtrl = TextEditingController(text: '5');
    final cashCtrl = TextEditingController(text: '50');
    final noteCtrl = TextEditingController();
    bool isDepositedInMachine = true;
    bool isReimbursed = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(backgroundColor: Colors.green.shade100, child: const Icon(Icons.currency_rupee, color: Colors.green)),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Customer Cash Payout & Machine Deposit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text('Customer asked cash • You feed bottles to get digital payout', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: bottlesCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Bottles from Customer *', prefixIcon: Icon(Icons.liquor)),
                      onChanged: (val) {
                        final b = int.tryParse(val) ?? 0;
                        setModalState(() {
                          cashCtrl.text = (b * 10).toString();
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: cashCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Manual Cash Handed Over (₹) *', prefixText: '₹ '),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: isDepositedInMachine,
                activeColor: Colors.green.shade700,
                title: const Text('Bottles Fed into Reverse Vending Machine', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text('Tracked in Audit Float & Work History (already in machine total)', style: TextStyle(fontSize: 11)),
                onChanged: (val) => setModalState(() => isDepositedInMachine = val ?? true),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: isReimbursed,
                activeColor: Colors.green.shade700,
                title: const Text('Digital Money Received from Machine (UPI/Wallet)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text('Replenishes your physical cash float', style: TextStyle(fontSize: 11)),
                onChanged: (val) => setModalState(() => isReimbursed = val ?? true),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Remarks / Transaction Note (Optional)',
                  hintText: 'e.g. Customer demanded cash, UPI credited to my GPay',
                  prefixIcon: Icon(Icons.edit_note),
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700, foregroundColor: Colors.white, minimumSize: const Size(0, 46)),
                icon: const Icon(Icons.check_circle),
                label: const Text('Submit Payout & Machine Deposit'),
                onPressed: () {
                  final b = int.tryParse(bottlesCtrl.text) ?? 1;
                  final a = double.tryParse(cashCtrl.text) ?? 10.0;
                  final stn = tracker.activeStation;

                  final record = ManualCashExchangeRecord(
                    id: 'EXC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
                    stationId: stn.stationId,
                    stationName: stn.stationName,
                    machineCode: stn.machineCode,
                    employeeName: stn.employeeName,
                    employeeId: stn.employeeId,
                    bottlesCollected: b,
                    cashPaidToCustomer: a,
                    isDepositedIntoMachine: isDepositedInMachine,
                    isDigitallyReimbursed: isReimbursed,
                    note: noteCtrl.text.trim(),
                    timestamp: TimeOfDay.now().format(context),
                    createdAt: DateTime.now(),
                  );

                  tracker.recordCashExchange(record);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Recorded: Paid ₹${a.toStringAsFixed(0)} cash for $b bottle(s). Fed to ${stn.machineCode}. Supervisor notified.'),
                      backgroundColor: Colors.green.shade800,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stn = tracker.activeStation;
    final inCratesHolding = (stn.todayBottlesReceived - stn.todayBottlesPacked).clamp(0, 9999);
    final isDark = context.isDark;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Text(tr('employee_duty_title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.schedule_rounded),
            tooltip: 'My Shift Timings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ShiftAttendanceScreen(
                    employeeId: tracker.activeEmployeeId,
                    employeeName: tracker.activeEmployeeName,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.event_note_rounded),
            tooltip: tr('apply_leave'),
            onPressed: () => showLeaveManagementSheet(context),
          ),
          const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 10, bottom: 10, right: 6),
              child: ThemeToggleButton(isCompact: true),
            ),
          ),
          const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 10, bottom: 10, right: 8),
              child: LanguageToggleButton(isCompact: true),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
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
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // SECTION 1: PRESENCE & LOCATION ATTENDANCE
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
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
                              Text(stn.stationName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              const SizedBox(height: 2),
                              Builder(builder: (_) {
                                final displayName = tracker.activeEmployeeName.isNotEmpty
                                    ? tracker.activeEmployeeName
                                    : (stn.employeeName.isNotEmpty ? stn.employeeName : 'Operator');
                                final displayId = tracker.activeEmployeeId.isNotEmpty
                                    ? tracker.activeEmployeeId
                                    : (stn.employeeId.isNotEmpty ? stn.employeeId : 'EMP');
                                return Text(
                                  'Machine: ${stn.machineCode} • Worker: $displayName (🪪 $displayId)',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                                );
                              }),
                            ],
                          ),
                        ),
                        Builder(builder: (_) {
                          final checkedInToday = tracker.isStationCheckedInToday(stn);
                          final badgeColor = checkedInToday
                              ? (isDark ? AppColors.darkSuccess : AppColors.success)
                              : (isDark ? AppColors.darkError : AppColors.error);
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: context.softTint(badgeColor, lightAlpha: 0.12, darkAlpha: 0.22),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: badgeColor.withOpacity(0.45)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (checkedInToday) ...[
                                  LivePulseIndicator(color: badgeColor, size: 6),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  checkedInToday ? tr('on_duty') : tr('checked_out'),
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                    const Divider(height: 20),
                    if (tracker.isStationCheckedInToday(stn) && (stn.lastCheckinAt != null || stn.checkInTime != null)) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: context.softTint(AppColors.success, lightAlpha: 0.09, darkAlpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: (isDark ? AppColors.darkSuccess : Colors.green.shade200).withOpacity(0.6)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.access_time, color: isDark ? AppColors.darkSuccess : Colors.green, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${tr('shift_started_at')}${stn.lastCheckinAt ?? formatIstTimestamp(stn.checkInTime)}',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextPrimary : Colors.green.shade900),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Builder(builder: (_) {
                          final checkedInToday = tracker.isStationCheckedInToday(stn);
                          return SizedBox(
                            height: 46,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: checkedInToday ? Colors.grey.shade400 : AppColors.success,
                                foregroundColor: Colors.white,
                              ),
                              icon: _isLocating
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.fact_check_outlined, size: 19),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(_isLocating ? 'Checking In...' : tr('shift_check_in'), style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              onPressed: (checkedInToday || _isLocating) ? null : _handleCheckIn,
                            ),
                          );
                        }),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 46,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: !stn.isPresent ? Colors.grey.shade400 : AppColors.error,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.logout, size: 19),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('shift_check_out'), style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                            onPressed: !stn.isPresent ? null : _handleCheckOut,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (tracker.hasApprovedLeaveToday(tracker.activeEmployeeId)) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: context.softTint(AppColors.info, lightAlpha: 0.09, darkAlpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: (isDark ? AppColors.accentCyan : Colors.blue.shade200).withOpacity(0.6)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.event_available, color: context.brandAccent, size: 17),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    tr('approved_leave_today_banner'),
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.primaryText),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.brandAccent,
                              side: BorderSide(color: context.brandAccent.withOpacity(0.5)),
                            ),
                            icon: const Icon(Icons.event_note_rounded, size: 18),
                            label: Text('${tr('apply_leave')} / ${tr('my_leaves')}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            onPressed: () => showLeaveManagementSheet(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // SUMMARY CARDS STRIP
            CinematicEntrance(
              index: 1,
              child: Row(
                children: [
                  Expanded(
                    child: _metricBox(
                      context,
                      tr('bottles_received'),
                      stn.todayBottlesReceived,
                      tr('bottles_unit'),
                      isDark ? AppColors.accentCyan : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricBox(
                      context,
                      tr('bottles_packed'),
                      stn.todayBottlesPacked,
                      tr('bottles_unit'),
                      isDark ? AppColors.darkWarning : AppColors.warning,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricBox(
                      context,
                      tr('crates_ready'),
                      inCratesHolding,
                      tr('bottles_unit'),
                      isDark ? Colors.tealAccent.shade200 : Colors.teal,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // SECTION 2: UPDATE CUSTOMER BOTTLES RECEIVED
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.arrow_downward, color: AppColors.primary, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('sec1_received_title'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                tr('sec1_received_sub'),
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(tr('sec1_received_hint'), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _receivedCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              hintText: 'e.g. 50',
                              prefixIcon: Icon(Icons.liquor),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(minimumSize: const Size(120, 48)),
                          onPressed: _submitReceived,
                          child: Text(tr('save_count')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Quick Action: Customer asks cash button (full width with wrapping)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.green.shade800,
                          side: BorderSide(color: Colors.green.shade600),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                        ),
                        icon: const Icon(Icons.currency_rupee, size: 18),
                        label: Text(
                          tr('record_cash_exchange'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: _showCashPayoutModal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // SECTION 3: COLLECTED & PACKED INTO CRATES
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.inventory_2_outlined, color: AppColors.warning, size: 20),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '2. Bin Clearance & Packing',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Empty machine & pack into crates',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text('When compartment is full, empty it, pack into crates and record below.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    const SizedBox(height: 14),

                    DropdownButtonFormField<String>(
                      value: _selectedVendor,
                      decoration: const InputDecoration(labelText: 'Target Recycling / Vendor Hub'),
                      items: _vendorOptions.map((v) => DropdownMenuItem(value: v, child: Text(v, style: const TextStyle(fontSize: 13)))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedVendor = v);
                      },
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _packedBottlesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Bottles Collected (Units)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _packedCratesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Crates Packed'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.warning),
                      icon: const Icon(Icons.save),
                      label: const Text('Save Packed Crate Details'),
                      onPressed: _submitPacked,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // SECTION 4: PACKAGES LOADED INTO TRUCK FOR VENDOR
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: Colors.deepPurple.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.local_shipping, color: Colors.deepPurple, size: 20),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '3. Truck Loading & Dispatch',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Vendor transport pickup',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text('When pickup truck arrives, record loaded package count and truck details.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    const SizedBox(height: 14),

                    DropdownButtonFormField<String>(
                      value: _selectedTruckVendor,
                      decoration: const InputDecoration(labelText: 'Select Vendor Transport'),
                      items: _vendorOptions.map((v) => DropdownMenuItem(value: v, child: Text(v, style: const TextStyle(fontSize: 13)))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedTruckVendor = v);
                      },
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _truckPackagesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Packages / Crates Loaded'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _truckBottlesCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Total Bottles in Load'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _truckPlateCtrl,
                            decoration: const InputDecoration(labelText: 'Truck Registration No. *', prefixIcon: Icon(Icons.pin, size: 18)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _truckDriverNameCtrl,
                            decoration: const InputDecoration(labelText: 'Driver Name *', prefixIcon: Icon(Icons.person, size: 18)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: _truckDriverMobileCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Driver Contact Mobile', prefixIcon: Icon(Icons.phone, size: 18)),
                    ),
                    const SizedBox(height: 16),

                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Confirm Truck Loading & Issue Gate Pass'),
                      onPressed: _submitTruckLoading,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // SECTION 4B: MACHINE FAULT / ISSUE REPORT
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: (tracker.activeStation.faultStatus == 'FAULT' ? Colors.red : Colors.teal).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            tracker.activeStation.faultStatus == 'FAULT' ? Icons.warning_amber_rounded : Icons.build_circle_outlined,
                            color: tracker.activeStation.faultStatus == 'FAULT' ? Colors.red : Colors.teal,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '4. Machine Fault / Issue Report',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Report vending machine errors to Admin immediately',
                                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: (tracker.activeStation.faultStatus == 'FAULT' ? Colors.red : AppColors.success).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            tracker.activeStation.faultStatus == 'FAULT' ? 'FAULT REPORTED' : 'OPERATIONAL',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: tracker.activeStation.faultStatus == 'FAULT' ? Colors.red : AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _selectedFaultType,
                      decoration: const InputDecoration(labelText: 'Fault / Issue Type'),
                      items: _faultOptions.map((f) => DropdownMenuItem(value: f, child: Text(f, style: const TextStyle(fontSize: 13)))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedFaultType = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _faultNotesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Fault Details / Notes (Optional)',
                        hintText: 'e.g. Bottle sensor not detecting PET bottles',
                        prefixIcon: Icon(Icons.note_alt_outlined, size: 18),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.camera_alt_outlined, size: 16),
                          label: Text(_faultPhotoName == null ? 'Attach Fault Photo' : 'Photo Attached ✓', style: const TextStyle(fontSize: 12)),
                          onPressed: () async {
                            try {
                              final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
                              if (picked != null && mounted) {
                                setState(() => _faultPhotoName = picked.name);
                              }
                            } catch (_) {}
                          },
                        ),
                        if (_faultPhotoName != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_faultPhotoName!, style: const TextStyle(fontSize: 11, color: Colors.teal), overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
                            icon: const Icon(Icons.report_problem_outlined, size: 18),
                            label: const Text('Report Machine Fault'),
                            onPressed: () {
                              final notesWithPhoto = _faultPhotoName != null
                                  ? '${_faultNotesCtrl.text.trim()} [Photo: $_faultPhotoName]'.trim()
                                  : _faultNotesCtrl.text;
                              tracker.reportMachineFault(
                                stationId: tracker.activeStation.stationId,
                                faultType: _selectedFaultType,
                                notes: notesWithPhoto,
                              );
                              _faultNotesCtrl.clear();
                              setState(() => _faultPhotoName = null);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Fault reported to Admin: $_selectedFaultType'), backgroundColor: Colors.red.shade700),
                              );
                            },
                          ),
                        ),
                        if (tracker.activeStation.faultStatus == 'FAULT') ...[
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: () {
                              tracker.resolveMachineFault(tracker.activeStation.stationId);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Machine marked Operational'), backgroundColor: AppColors.success),
                              );
                            },
                            child: const Text('Mark Fixed'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // SECTION 5: DAMAGED / REJECTED BOTTLES TRACKER (Modern UI)
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.deepOrange.shade100),
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    colors: [Colors.white, Colors.deepOrange.shade50.withOpacity(0.35)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.deepOrange.shade400, Colors.red.shade600],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.deepOrange.withOpacity(0.25),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.delete_sweep_rounded, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr('sec5_damaged_title'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              Text(tr('sec5_damaged_sub'), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.deepOrange.shade50,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.deepOrange.shade200),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.report_gmailerrorred_rounded, size: 14, color: Colors.deepOrange.shade800),
                              const SizedBox(width: 4),
                              Text(
                                '${stn.todayBottlesDamaged} ${tr('damaged_bottles')}',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.deepOrange.shade900),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _damagedCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Damaged Count *',
                        hintText: 'e.g. 12',
                        prefixIcon: Icon(Icons.recycling_outlined, color: Colors.deepOrange.shade700),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final r in [
                          ('Crushed / Broken', Icons.compress_rounded),
                          ('Contaminated / Dirty', Icons.cleaning_services_outlined),
                          ('Cap / Label Rejected', Icons.do_not_disturb_on_outlined),
                          ('Other', Icons.more_horiz),
                        ])
                          ChoiceChip(
                            avatar: Icon(
                              r.$2,
                              size: 15,
                              color: _selectedDamageReason == r.$1 ? Colors.white : Colors.deepOrange.shade700,
                            ),
                            label: Text(
                              r.$1,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _selectedDamageReason == r.$1 ? Colors.white : context.primaryText,
                              ),
                            ),
                            selectedColor: Colors.deepOrange.shade600,
                            backgroundColor: context.surfaceVariantBg,
                            selected: _selectedDamageReason == r.$1,
                            onSelected: (_) => setState(() => _selectedDamageReason = r.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _damageNotesCtrl,
                      decoration: const InputDecoration(labelText: 'Remarks (Optional)', prefixIcon: Icon(Icons.notes)),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepOrange.shade700,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.add_task_rounded, size: 19),
                        label: Text(tr('log_damage_btn'), style: const TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () {
                          final cnt = int.tryParse(_damagedCtrl.text.trim()) ?? 0;
                          if (cnt <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please enter damaged bottle count > 0.')),
                            );
                            return;
                          }
                          tracker.addBottlesDamaged(
                            count: cnt,
                            reason: _selectedDamageReason,
                            notes: _damageNotesCtrl.text.trim(),
                          );
                          _damagedCtrl.clear();
                          _damageNotesCtrl.clear();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Logged $cnt damaged bottle(s) ($_selectedDamageReason).'), backgroundColor: Colors.deepOrange.shade700),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // SECTION 6: CUSTOMER FEEDBACK & MACHINE COMPLAINTS (v1.2.0)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(8)),
                          child: Icon(Icons.support_agent_rounded, color: Colors.indigo.shade700, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('customer_feedback_title'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                tr('customer_feedback_sub'),
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: Center(child: Text(tr('complaint_label'), style: const TextStyle(fontWeight: FontWeight.bold))),
                            selected: _feedbackType == 'COMPLAINT',
                            selectedColor: Colors.red.shade100,
                            onSelected: (_) => setState(() => _feedbackType = 'COMPLAINT'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: Center(child: Text(tr('feedback_label'), style: const TextStyle(fontWeight: FontWeight.bold))),
                            selected: _feedbackType == 'FEEDBACK',
                            selectedColor: Colors.green.shade100,
                            onSelected: (_) => setState(() {
                              _feedbackType = 'FEEDBACK';
                              if (_feedbackSeverity == 'HIGH') _feedbackSeverity = 'LOW';
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _feedbackCategory,
                      decoration: const InputDecoration(labelText: 'Issue / Feedback Category'),
                      items: const [
                        'Cash Not Dispensed',
                        'Sensor / Jam',
                        'Machine Dirty',
                        'Operator Support',
                        'Positive Feedback',
                        'Other',
                      ].map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13)))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _feedbackCategory = v);
                      },
                    ),
                    if (_feedbackType == 'COMPLAINT') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: ['LOW', 'MEDIUM', 'HIGH'].map((sev) {
                          final sel = _feedbackSeverity == sev;
                          return ChoiceChip(
                            label: Text('Severity: $sev', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: sel ? Colors.white : context.primaryText)),
                            selected: sel,
                            selectedColor: sev == 'HIGH' ? AppColors.error : (sev == 'MEDIUM' ? Colors.orange.shade700 : Colors.teal),
                            backgroundColor: context.surfaceVariantBg,
                            onSelected: (_) => setState(() => _feedbackSeverity = sev),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _custNameCtrl,
                            decoration: const InputDecoration(labelText: 'Customer Name (Opt)', prefixIcon: Icon(Icons.person_outline, size: 18)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _custMobileCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(labelText: 'Customer Mobile (Opt)', prefixIcon: Icon(Icons.phone_outlined, size: 18)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _feedbackNotesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Complaint / Feedback Details *',
                        hintText: 'Describe the issue or customer comment clearly...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.indigo.shade700,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: _submittingFeedback
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.send_rounded, size: 18),
                        label: Text(tr('submit_feedback_btn'), style: const TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: _submittingFeedback
                            ? null
                            : () async {
                                final notes = _feedbackNotesCtrl.text.trim();
                                if (notes.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Please enter details before submitting.')),
                                  );
                                  return;
                                }
                                setState(() => _submittingFeedback = true);
                                final res = await tracker.submitCustomerFeedback(
                                  stationId: stn.stationId,
                                  feedbackType: _feedbackType,
                                  category: _feedbackCategory,
                                  severity: _feedbackSeverity,
                                  customerName: _custNameCtrl.text.trim(),
                                  customerMobile: _custMobileCtrl.text.trim(),
                                  notes: notes,
                                );
                                if (!mounted) return;
                                setState(() => _submittingFeedback = false);
                                if (res['success'] == true) {
                                  _custNameCtrl.clear();
                                  _custMobileCtrl.clear();
                                  _feedbackNotesCtrl.clear();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Customer report submitted! Supervisors & Admin notified.'),
                                      backgroundColor: AppColors.success,
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(res['error']?.toString() ?? 'Failed to submit report.'),
                                      backgroundColor: AppColors.error,
                                    ),
                                  );
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // SECTION 7: TODAY'S LIVE DUTY LOG TIMELINE
            const Text('Today\'s Live Duty & Truck Loading Feed', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 8),

            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tracker.recentDutyLogs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, idx) {
                final log = tracker.recentDutyLogs[idx];
                final isReceived = log.entryType == 'RECEIVED';
                final isTruck = log.entryType == 'TRUCK_LOADED';
                final isDamaged = log.entryType == 'DAMAGED';
                final canModify = log.entryType == 'RECEIVED' || log.entryType == 'PACKED' || log.entryType == 'DAMAGED';

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor: isTruck
                              ? Colors.deepPurple.withOpacity(0.12)
                              : (isDamaged
                                  ? Colors.deepOrange.withOpacity(0.12)
                                  : (isReceived ? AppColors.primary : AppColors.warning).withOpacity(0.12)),
                          child: Icon(
                            isTruck
                                ? Icons.local_shipping
                                : (isDamaged
                                    ? Icons.broken_image_outlined
                                    : (isReceived ? Icons.arrow_downward : Icons.inventory_2)),
                            color: isTruck
                                ? Colors.deepPurple
                                : (isDamaged ? Colors.deepOrange : (isReceived ? AppColors.primary : AppColors.warning)),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isTruck
                                    ? 'Truck Loaded: ${log.crateCount} Packages (${log.bottleCount} btls)'
                                    : (isDamaged
                                        ? 'Damaged: ${log.bottleCount} Bottles'
                                        : (isReceived
                                            ? 'Received: +${log.bottleCount} Bottles'
                                            : 'Packed: ${log.bottleCount} Bottles (${log.crateCount} crates)')),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isTruck
                                    ? '${log.vendorName} • Driver: ${log.vehicleOrDriver} (${log.timestamp})'
                                    : (isDamaged
                                        ? '${log.vendorName ?? 'Damaged'} (${log.timestamp})'
                                        : (isReceived ? 'Machine counter update at ${log.timestamp}' : '${log.vendorName} (${log.timestamp})')),
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              isTruck ? 'DISPATCHED' : (isReceived ? '+${log.bottleCount}' : '-${log.bottleCount}'),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isTruck
                                    ? Colors.deepPurple
                                    : (isDamaged ? Colors.deepOrange : (isReceived ? AppColors.primary : AppColors.warning)),
                                fontSize: isTruck ? 11 : 14,
                              ),
                            ),
                            if (canModify)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.edit_outlined, size: 17, color: AppColors.primary),
                                    tooltip: tr('edit_count'),
                                    onPressed: () => _showEditDutyLogDialog(log),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
                                    tooltip: tr('delete_entry'),
                                    onPressed: () => _confirmDeleteDutyLog(log),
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
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _metricBox(BuildContext context, String title, int numericVal, String unit, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.softTint(color, lightAlpha: 0.08, darkAlpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedMetricText(
            value: numericVal,
            suffix: ' $unit',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color),
          ),
          const SizedBox(height: 3),
          Text(title, style: TextStyle(fontSize: 10, color: context.secondaryText)),
        ],
      ),
    );
  }

  Future<void> _showEditDutyLogDialog(DailyDutyLogEntry log) async {
    final bottlesCtrl = TextEditingController(text: '${log.bottleCount}');
    final cratesCtrl = TextEditingController(text: '${log.crateCount}');
    final notesCtrl = TextEditingController(text: log.vehicleOrDriver ?? '');

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text('${tr('edit_count')} (${log.entryType})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: bottlesCtrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Corrected Bottle Count *'),
            ),
            if (log.entryType == 'PACKED') ...[
              const SizedBox(height: 10),
              TextField(
                controller: cratesCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Corrected Crates Count'),
              ),
            ],
            if (log.entryType == 'DAMAGED') ...[
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Remarks / Notes'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx, false), child: Text(tr('cancel'))),
          ElevatedButton(
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Save Correction'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final newBtl = int.tryParse(bottlesCtrl.text.trim()) ?? 0;
    final newCrt = int.tryParse(cratesCtrl.text.trim()) ?? (log.crateCount ?? 0);
    if (newBtl <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bottle count must be > 0 (or delete entry instead).')),
      );
      return;
    }
    await tracker.updateDutyLogEntry(
      entry: log,
      newBottleCount: newBtl,
      newCrateCount: newCrt,
      newNotes: notesCtrl.text.trim(),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated ${log.entryType} entry to $newBtl bottles.'), backgroundColor: AppColors.success),
      );
    }
  }

  Future<void> _confirmDeleteDutyLog(DailyDutyLogEntry log) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            const SizedBox(width: 8),
            Text(tr('delete_entry'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Remove mistaken ${log.entryType} entry of ${log.bottleCount} bottle(s)?\n\n'
          'Your station\'s daily total will be reduced automatically.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx, false), child: Text(tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Yes, Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await tracker.deleteDutyLogEntry(log);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Removed mistaken ${log.entryType} entry (${log.bottleCount} btls).'), backgroundColor: Colors.orange.shade800),
      );
    }
  }
}
