import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/duty_log_model.dart';
import '../models/duty_feed_entry.dart';
import '../models/onboarding_model.dart';
import '../models/cash_exchange_model.dart';
import '../models/leave_and_activity_models.dart';
import 'api_service.dart';

class TrackerService extends ChangeNotifier {
  static final TrackerService _instance = TrackerService._internal();
  factory TrackerService() => _instance;
  TrackerService._internal() {
    _initStationsAndStaff();
    loadSavedCredentials();
    loadSavedStationOverrides();
    syncWithCloud();
  }

  Future<void> loadSavedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (int i = 0; i < registeredEmployees.length; i++) {
        final emp = registeredEmployees[i];
        final savedPass = prefs.getString('emp_password_${emp.employeeId}');
        final isTemp = prefs.getBool('emp_is_temp_${emp.employeeId}');
        if (savedPass != null && isTemp != null) {
          registeredEmployees[i] = emp.copyWith(
            password: savedPass,
            isTemporaryPassword: isTemp,
          );
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadSavedStationOverrides() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final editedIds = prefs.getStringList('edited_station_ids') ?? [];
      for (final id in editedIds) {
        final stnIdx = stations.indexWhere((s) => s.stationId == id);
        final savedName = prefs.getString('stn_name_$id');
        final savedCode = prefs.getString('stn_code_$id');
        final savedAddr = prefs.getString('stn_addr_$id');
        final savedEmpId = prefs.getString('stn_emp_id_$id');
        final savedEmpName = prefs.getString('stn_emp_name_$id');

        if (stnIdx != -1) {
          stations[stnIdx] = stations[stnIdx].copyWith(
            stationName: savedName ?? stations[stnIdx].stationName,
            machineCode: savedCode ?? stations[stnIdx].machineCode,
            address: savedAddr ?? stations[stnIdx].address,
            employeeId: savedEmpId ?? stations[stnIdx].employeeId,
            employeeName: savedEmpName ?? stations[stnIdx].employeeName,
          );
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  // ==========================================
  // Session Persistence, Remember Me & Auto-Login
  // ==========================================
  Future<void> saveLoginSession({
    required String role,
    required String userId,
    required String userName,
    String? stationId,
    String? hrmsRole,
    String? hrmsZone,
    bool rememberId = false,
    String? loginIdentifier,
    String? password,
    String? loginTab,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final effectiveHrmsRole = (hrmsRole != null && hrmsRole.isNotEmpty) ? hrmsRole : (role == 'supervisor' ? 'supervisor' : 'employee');
      final effectiveHrmsZone = (hrmsZone != null && hrmsZone.isNotEmpty) ? hrmsZone : 'ALL';
      final effectiveUiRole = (effectiveHrmsRole == 'admin' ||
              effectiveHrmsRole == 'manager' ||
              effectiveHrmsRole == 'supervisor' ||
              effectiveHrmsRole == 'hr' ||
              effectiveHrmsRole == 'accounts')
          ? 'supervisor'
          : role;

      await prefs.setBool('auth_is_logged_in', true);
      await prefs.setString('auth_role', effectiveUiRole);
      await prefs.setString('auth_hrms_role', effectiveHrmsRole);
      await prefs.setString('auth_hrms_zone', effectiveHrmsZone);
      await prefs.setString('auth_user_id', userId);
      await prefs.setString('auth_user_name', userName);
      if (stationId != null && stationId.isNotEmpty && effectiveHrmsRole == 'employee') {
        await prefs.setString('auth_station_id', stationId);
      } else {
        await prefs.remove('auth_station_id');
      }

      await prefs.setBool('remember_me', rememberId);
      if (rememberId) {
        final effectiveLoginId = (loginIdentifier != null && loginIdentifier.trim().isNotEmpty)
            ? loginIdentifier.trim()
            : userId;
        await prefs.setString('saved_login_id', effectiveLoginId);
        if (password != null && password.isNotEmpty) {
          await prefs.setString('saved_login_password', password);
        }
        if (loginTab != null && loginTab.isNotEmpty) {
          await prefs.setString('saved_login_role', loginTab);
        }
      } else {
        await prefs.remove('saved_login_id');
        await prefs.remove('saved_login_password');
        await prefs.remove('saved_login_role');
      }

      currentRole = effectiveUiRole;
      currentHrmsRole = effectiveHrmsRole;
      currentHrmsZone = effectiveHrmsZone;
      activeEmployeeId = userId;
      activeEmployeeName = userName;
      if (stationId != null && stationId.isNotEmpty && effectiveHrmsRole == 'employee') {
        activeStationId = stationId;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[TrackerService] saveLoginSession error: $e');
    }
  }

  Future<void> clearLoginSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('auth_is_logged_in', false);
      await prefs.remove('auth_role');
      await prefs.remove('auth_hrms_role');
      await prefs.remove('auth_hrms_zone');
      await prefs.remove('auth_user_id');
      await prefs.remove('auth_user_name');
      await prefs.remove('auth_station_id');

      // Ensure remembered credentials are cleared if Remember Me is disabled
      final rememberMe = prefs.getBool('remember_me') ?? false;
      if (!rememberMe) {
        await prefs.remove('saved_login_id');
        await prefs.remove('saved_login_password');
        await prefs.remove('saved_login_role');
      }

      currentRole = 'supervisor';
      activeEmployeeId = '';
      activeEmployeeName = '';
      notifyListeners();
    } catch (e) {
      debugPrint('[TrackerService] clearLoginSession error: $e');
    }
  }

  Future<void> setRememberMeEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('remember_me', enabled);
      if (!enabled) {
        await prefs.remove('saved_login_id');
        await prefs.remove('saved_login_password');
        await prefs.remove('saved_login_role');
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> getRememberedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final remember = prefs.getBool('remember_me') ?? false;
      if (!remember) {
        await prefs.remove('saved_login_id');
        await prefs.remove('saved_login_password');
        await prefs.remove('saved_login_role');
        return {'rememberMe': false, 'loginId': '', 'password': '', 'loginRole': 'employee'};
      }
      return {
        'rememberMe': true,
        'loginId': prefs.getString('saved_login_id') ?? '',
        'password': prefs.getString('saved_login_password') ?? '',
        'loginRole': prefs.getString('saved_login_role') ?? 'employee',
      };
    } catch (_) {
      return {'rememberMe': false, 'loginId': '', 'password': '', 'loginRole': 'employee'};
    }
  }

  Future<Map<String, dynamic>?> getActiveSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('auth_is_logged_in') ?? false;
      if (!isLoggedIn) return null;

      final role = prefs.getString('auth_role');
      final savedHrmsRole = prefs.getString('auth_hrms_role');
      final savedHrmsZone = prefs.getString('auth_hrms_zone');
      final userId = prefs.getString('auth_user_id');
      final userName = prefs.getString('auth_user_name');
      final stationId = prefs.getString('auth_station_id');

      if (role != null && userId != null) {
        final upperId = userId.toUpperCase();
        final resolvedHrmsRole = (savedHrmsRole != null && savedHrmsRole.isNotEmpty)
            ? savedHrmsRole
            : (upperId == 'ADMIN-01'
                ? 'admin'
                : (upperId.startsWith('MGR-')
                    ? 'manager'
                    : (upperId.startsWith('SUP-') ? 'supervisor' : role)));
        final isLeadership = resolvedHrmsRole == 'admin' || resolvedHrmsRole == 'manager' || resolvedHrmsRole == 'supervisor';
        currentRole = isLeadership ? 'supervisor' : 'employee';
        currentHrmsRole = resolvedHrmsRole;
        currentHrmsZone = (savedHrmsZone != null && savedHrmsZone.isNotEmpty) ? savedHrmsZone : 'ALL';
        activeEmployeeId = userId;
        activeEmployeeName = userName ?? (isLeadership ? 'System Administrator' : 'Operator');
        if (!isLeadership && stationId != null && stationId.isNotEmpty) {
          activeStationId = stationId;
        }
        notifyListeners();
        return {
          'role': currentRole,
          'hrmsRole': currentHrmsRole,
          'hrmsZone': currentHrmsZone,
          'userId': userId,
          'userName': userName,
          'stationId': stationId,
        };
      }
    } catch (e) {
      debugPrint('[TrackerService] getActiveSession error: $e');
    }
    return null;
  }

  Future<String?> getSavedLoginId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('saved_login_id');
    } catch (_) {
      return null;
    }
  }

  Future<void> _enqueueOfflineAction(Map<String, dynamic> action) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('pending_sync_queue_v1') ?? [];
      list.add(jsonEncode(action));
      await prefs.setStringList('pending_sync_queue_v1', list);
    } catch (e) {
      debugPrint('[TrackerService] enqueueOfflineAction error: $e');
    }
  }

  Future<void> _flushOfflineQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('pending_sync_queue_v1') ?? [];
      if (list.isEmpty) return;
      final remaining = <String>[];
      for (final raw in list) {
        final item = jsonDecode(raw) as Map<String, dynamic>;
        bool ok = false;
        switch (item['type']) {
          case 'RECEIVED':
            ok = await ApiService.postBottlesReceived(
              stationId: item['stationId'] ?? '',
              employeeId: item['employeeId'] ?? '',
              bottleCount: item['bottleCount'] ?? 0,
            );
            break;
          case 'PACKED':
            ok = await ApiService.postBottlesPacked(
              stationId: item['stationId'] ?? '',
              employeeId: item['employeeId'] ?? '',
              bottleCount: item['bottleCount'] ?? 0,
              crateCount: item['crateCount'] ?? 0,
              vendorName: item['vendorName'] ?? '',
              driverOrVehicle: item['driverOrVehicle'] ?? '',
            );
            break;
          case 'TRUCK_LOADED':
            ok = await ApiService.postTruckLoading(
              stationId: item['stationId'] ?? '',
              machineCode: item['machineCode'] ?? '',
              employeeId: item['employeeId'] ?? '',
              employeeName: item['employeeName'] ?? '',
              vendorName: item['vendorName'] ?? '',
              packagesCount: item['packagesCount'] ?? 1,
              totalBottlesLoaded: item['totalBottlesLoaded'] ?? 0,
              truckVehicleNumber: item['truckVehicleNumber'] ?? '',
              driverName: item['driverName'] ?? '',
              driverMobile: item['driverMobile'] ?? '',
            );
            break;
          case 'CASH_EXCHANGE':
            ok = await ApiService.postCashExchange(
              stationId: item['stationId'] ?? '',
              machineCode: item['machineCode'] ?? '',
              employeeId: item['employeeId'] ?? '',
              employeeName: item['employeeName'] ?? '',
              cashPaidToCustomer: (item['cashPaidToCustomer'] as num?)?.toDouble() ?? 0.0,
              bottlesCollected: item['bottlesCollected'] ?? 0,
            );
            break;
          case 'ATTENDANCE':
            final attRes = await ApiService.sendAttendanceWithResult(
              employeeId: item['employeeId'] ?? '',
              employeeName: item['employeeName'] ?? '',
              stationId: item['stationId'] ?? '',
              isPresent: item['isPresent'] == true,
              statusOverride: item['statusOverride'],
              latitude: (item['latitude'] as num?)?.toDouble(),
              longitude: (item['longitude'] as num?)?.toDouble(),
              locationName: item['locationName'],
              selfieBase64: item['selfieBase64'],
              bypassGeofence: true,
            );
            ok = attRes['success'] == true || attRes['geofenceBlocked'] == true;
            break;
        }
        if (!ok) remaining.add(raw);
      }
      await prefs.setStringList('pending_sync_queue_v1', remaining);
    } catch (e) {
      debugPrint('[TrackerService] flushOfflineQueue error: $e');
    }
  }

  Future<void> syncWithCloud() async {
    try {
      await _flushOfflineQueue();
      // 1. Fetch live fleet stations from Hostinger MySQL
      final liveStations = await ApiService.fetchLiveFleet();
      if (liveStations != null && liveStations.isNotEmpty) {
        stations.clear();
        stations.addAll(liveStations);

        // Preserve active logged-in field operator identity across background sync (never overwrite with Admin/Supervisor/Manager)
        if (currentRole == 'employee' &&
            activeEmployeeName.isNotEmpty &&
            activeEmployeeId.isNotEmpty &&
            activeEmployeeId != 'ADMIN-01' &&
            !activeEmployeeId.startsWith('SUP-') &&
            !activeEmployeeId.startsWith('MGR-') &&
            activeStationId.isNotEmpty) {
          final activeIdx = stations.indexWhere((s) => s.stationId == activeStationId);
          if (activeIdx != -1) {
            stations[activeIdx] = stations[activeIdx].copyWith(
              employeeName: activeEmployeeName,
              employeeId: activeEmployeeId,
            );
          }
        }

        // Apply local saved station overrides and cumulative bottle counts so server sync NEVER overwrites user updates
        try {
          final prefs = await SharedPreferences.getInstance();
          final editedIds = prefs.getStringList('edited_station_ids') ?? [];
          for (final id in editedIds) {
            final stnIdx = stations.indexWhere((s) => s.stationId == id);
            if (stnIdx != -1) {
              final savedName = prefs.getString('stn_name_$id');
              final savedCode = prefs.getString('stn_code_$id');
              final savedAddr = prefs.getString('stn_addr_$id');
              final savedEmpId = prefs.getString('stn_emp_id_$id');
              final savedEmpName = prefs.getString('stn_emp_name_$id');

              stations[stnIdx] = stations[stnIdx].copyWith(
                stationName: savedName ?? stations[stnIdx].stationName,
                machineCode: savedCode ?? stations[stnIdx].machineCode,
                address: savedAddr ?? stations[stnIdx].address,
                employeeId: savedEmpId ?? stations[stnIdx].employeeId,
                employeeName: savedEmpName ?? stations[stnIdx].employeeName,
              );
            }
          }

          // Merge local cumulative bottle counts (preserves employee entries if server hasn't updated yet)
          for (int i = 0; i < stations.length; i++) {
            final stnId = stations[i].stationId;
            final localRecv = prefs.getInt('stn_recv_$stnId') ?? 0;
            final localPack = prefs.getInt('stn_pack_$stnId') ?? 0;
            final localCrates = prefs.getInt('stn_crates_$stnId') ?? 0;

            final effectiveRecv = localRecv > stations[i].todayBottlesReceived ? localRecv : stations[i].todayBottlesReceived;
            final effectivePack = localPack > stations[i].todayBottlesPacked ? localPack : stations[i].todayBottlesPacked;
            final effectiveCrates = localCrates > stations[i].todayCratesPacked ? localCrates : stations[i].todayCratesPacked;

            if (effectiveRecv != stations[i].todayBottlesReceived ||
                effectivePack != stations[i].todayBottlesPacked ||
                effectiveCrates != stations[i].todayCratesPacked) {
              stations[i] = stations[i].copyWith(
                todayBottlesReceived: effectiveRecv,
                todayBottlesPacked: effectivePack,
                todayCratesPacked: effectiveCrates,
              );
            }
          }
        } catch (_) {}
      }

      // 2. Fetch live employees from Hostinger MySQL
      final apps = await ApiService.fetchOnboardingApplications();
      if (apps != null) {
        final prefs = await SharedPreferences.getInstance();
        for (final app in apps) {
          final empId = app['employeeId'] ?? '';
          if (empId.isEmpty || empId == 'ADMIN-01') continue;
          final existingIdx = registeredEmployees.indexWhere((e) => e.employeeId == empId);

          // Check if permanent password was set locally or in database
          final localSavedPass = prefs.getString('emp_password_$empId');
          final localIsTemp = prefs.getBool('emp_is_temp_$empId');

          bool isTemp = true;
          if (localIsTemp != null) {
            isTemp = localIsTemp;
          } else if (app['isTemporaryPassword'] != null) {
            final val = app['isTemporaryPassword'];
            isTemp = val == 1 || val == true || val == '1';
          } else if (existingIdx != -1) {
            isTemp = registeredEmployees[existingIdx].isTemporaryPassword;
          }

          String effectivePassword = app['password'] ?? app['temporaryPassword'] ?? 'Kvm@2026';
          if (localSavedPass != null && localSavedPass.isNotEmpty) {
            effectivePassword = localSavedPass;
          } else if (existingIdx != -1 && !registeredEmployees[existingIdx].isTemporaryPassword) {
            effectivePassword = registeredEmployees[existingIdx].password;
          }

          final warnVal = app['missedCheckoutWarning'];
          final hasMissedWarn = warnVal == 1 || warnVal == true || warnVal == '1';
          final empRole = (app['role'] ?? (empId.startsWith('MGR-') ? 'manager' : (empId.startsWith('SUP-') ? 'supervisor' : 'employee'))).toString().toLowerCase();
          final empZone = (app['assignedZone'] ?? (empRole == 'manager' ? 'ALL' : 'North')).toString();

          final regEmp = RegisteredEmployee(
            employeeId: empId,
            fullName: app['fullName'] ?? 'Staff',
            mobileNumber: app['mobileNumber'] ?? '',
            email: app['email'] ?? '',
            role: empRole,
            assignedZone: empZone,
            assignedStationId: app['assignedStationId'] ?? (empRole == 'employee' ? 'STN-001' : ''),
            assignedStationName: app['assignedStationName'] ?? (empRole == 'supervisor' ? '$empZone Zone' : 'Assigned Station'),
            password: effectivePassword,
            isTemporaryPassword: isTemp,
            passwordSetDate: DateTime.now(),
            submittedDocuments: const [],
            onboardingStatus: app['onboardingStatus'] ?? 'VERIFIED',
            missedCheckoutWarning: hasMissedWarn,
            lastMissedCheckoutAt: app['lastMissedCheckoutAt']?.toString(),
            registeredAt: DateTime.tryParse(app['submittedAt'] ?? '') ?? DateTime.now(),
          );
          if (existingIdx != -1) {
            registeredEmployees[existingIdx] = regEmp;
          } else {
            // Also deduplicate any local record sharing the same normalized mobile number
            final normAppMobile = (app['mobileNumber'] ?? '').toString().replaceAll(RegExp(r'\D'), '');
            final mobileDupIdx = normAppMobile.isEmpty
                ? -1
                : registeredEmployees.indexWhere((e) {
                    final exNorm = e.mobileNumber.replaceAll(RegExp(r'\D'), '');
                    return exNorm == normAppMobile ||
                        (exNorm.length >= 10 && normAppMobile.length >= 10 &&
                            exNorm.substring(exNorm.length - 10) == normAppMobile.substring(normAppMobile.length - 10));
                  });
            if (mobileDupIdx != -1) {
              registeredEmployees[mobileDupIdx] = regEmp;
            } else {
              registeredEmployees.insert(0, regEmp);
            }
          }
        }
      }
      final cloudFaults = await ApiService.fetchFaults();
      if (cloudFaults != null) {
        faultLogs.clear();
        for (final f in cloudFaults) {
          final record = MachineFaultRecord(
            id: '${f['id'] ?? ''}',
            stationId: f['stationId'] ?? '',
            stationName: f['stationName'] ?? '',
            machineCode: f['machineCode'] ?? '',
            reportedByName: f['reportedByName'] ?? 'Field Worker',
            reportedById: f['reportedById'] ?? 'N/A',
            faultType: f['faultType'] ?? 'Other',
            notes: f['notes'] ?? '',
            timestamp: f['timestamp'] ?? '',
            status: f['status'] ?? 'OPEN',
          );
          faultLogs.add(record);
          if (record.status == 'OPEN') {
            final sIdx = stations.indexWhere((s) => s.stationId == record.stationId);
            if (sIdx != -1) {
              stations[sIdx] = stations[sIdx].copyWith(
                faultStatus: 'FAULT',
                faultType: record.faultType,
                faultNotes: record.notes,
              );
            }
          }
        }
      }
      final cloudCash = await ApiService.fetchCashExchanges();
      if (cloudCash != null) {
        cashExchanges.clear();
        for (final c in cloudCash) {
          final stnId = c['stationId'] ?? '';
          final matchingStn = stations.where((s) => s.stationId == stnId).firstOrNull;
          cashExchanges.add(
            ManualCashExchangeRecord(
              id: '${c['id'] ?? ''}',
              stationId: stnId,
              stationName: matchingStn?.stationName ?? c['machineCode'] ?? 'Station',
              machineCode: c['machineCode'] ?? '',
              employeeId: c['employeeId'] ?? '',
              employeeName: c['employeeName'] ?? '',
              cashPaidToCustomer: double.tryParse('${c['cashPaidToCustomer'] ?? 0}') ?? 0.0,
              bottlesCollected: int.tryParse('${c['bottlesCollected'] ?? 0}') ?? 0,
              isDepositedIntoMachine: c['isDepositedIntoMachine'] == 1 || c['isDepositedIntoMachine'] == true,
              isDigitallyReimbursed: c['isDigitallyReimbursed'] == 1 || c['isDigitallyReimbursed'] == true,
              timestamp: c['timestamp'] ?? '',
              createdAt: DateTime.tryParse('${c['timestamp'] ?? ''}') ?? DateTime.now(),
            ),
          );
        }
      }
      notifyListeners();
      // Non-blocking secondary cloud syncs for leaves, customer feedbacks & activity notifications
      final zoneParam = isSupervisorRestricted && currentHrmsZone != 'ALL' ? currentHrmsZone : null;
      final cloudLeaves = await ApiService.fetchLeaveRequests(zone: zoneParam);
      if (cloudLeaves != null) {
        leaveRequests
          ..clear()
          ..addAll(cloudLeaves);
      }
      final cloudFeedbacks = await ApiService.fetchCustomerFeedbacks(zone: zoneParam);
      if (cloudFeedbacks != null) {
        customerFeedbacks
          ..clear()
          ..addAll(cloudFeedbacks);
      }
      final cloudNotifs = await ApiService.fetchActivityNotifications(zone: zoneParam);
      if (cloudNotifs != null) {
        activityNotifications
          ..clear()
          ..addAll(cloudNotifs);
      }
      final cloudHubs = await ApiService.fetchHubs();
      if (cloudHubs != null && cloudHubs.isNotEmpty) {
        hubs
          ..clear()
          ..addAll(cloudHubs);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[TrackerService] syncWithCloud error: $e');
    }
  }

  String currentRole = 'supervisor';
  String currentHrmsRole = 'admin'; // 'admin' | 'manager' | 'hr' | 'accounts' | 'supervisor' | 'employee'
  String currentHrmsZone = 'ALL'; // 'North' | 'South' | 'East' | 'West' | 'ALL'
  bool get isSupervisorRestricted => currentHrmsRole == 'supervisor';
  bool get isHrOrAccounts => currentHrmsRole == 'hr' || currentHrmsRole == 'accounts';

  List<String> get stateNames {
    final list = <String>[];
    for (final s in stations) {
      if (s.stateName.trim().isNotEmpty && !list.contains(s.stateName.trim())) {
        list.add(s.stateName.trim());
      }
    }
    return list.isNotEmpty ? list : ['Tamil Nadu'];
  }

  List<String> districtsForState(String? state) {
    final list = <String>[];
    for (final s in stations) {
      if (state != null && state != 'All' && s.stateName != state) continue;
      if (s.districtName.trim().isNotEmpty && !list.contains(s.districtName.trim())) {
        list.add(s.districtName.trim());
      }
    }
    return list.isNotEmpty ? list : ['Tiruvannamalai'];
  }

  List<String> hubsForDistrict(String? state, String? district) {
    final list = <String>[];
    for (final s in stations) {
      if (state != null && state != 'All' && s.stateName != state) continue;
      if (district != null && district != 'All' && s.districtName != district) continue;
      if (s.zone.trim().isNotEmpty && !list.contains(s.zone.trim())) {
        list.add(s.zone.trim());
      }
    }
    return list.isNotEmpty ? list : hubNames;
  }
  List<String> get supervisorHubs {
    return currentHrmsZone
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.toUpperCase() != 'ALL' && e != 'Unassigned')
        .toList();
  }

  bool matchesSupervisorHub(String zoneName) {
    if (!isSupervisorRestricted) return true;
    final hubs = supervisorHubs;
    if (hubs.isEmpty || currentHrmsZone.toUpperCase() == 'ALL') return true;
    return hubs.any((h) => h.toLowerCase() == zoneName.trim().toLowerCase());
  }

  List<StationDutyLog> get visibleStations {
    if (isSupervisorRestricted) {
      return stations.where((s) => matchesSupervisorHub(s.zone)).toList();
    }
    return stations;
  }
  String activeEmployeeName = '';
  String activeEmployeeId = '';
  String activeStationId = 'STN-001';

  final List<StationDutyLog> stations = [];
  final List<DailyDutyLogEntry> recentDutyLogs = [];
  final List<RegisteredEmployee> registeredEmployees = [];
  final List<TruckLoadingRecord> truckDispatches = [];
  final List<ManualCashExchangeRecord> cashExchanges = [];
  final List<MachineFaultRecord> faultLogs = [];
  final List<LeaveRequestRecord> leaveRequests = [];
  final List<CustomerFeedbackRecord> customerFeedbacks = [];
  final List<ActivityNotificationRecord> activityNotifications = [];
  final List<HubRecord> hubs = [
    HubRecord(hubId: 'HUB-001', hubName: 'North', description: 'North Hub'),
    HubRecord(hubId: 'HUB-002', hubName: 'South', description: 'South Hub'),
    HubRecord(hubId: 'HUB-003', hubName: 'East', description: 'East Hub'),
    HubRecord(hubId: 'HUB-004', hubName: 'West', description: 'West Hub'),
  ];

  List<String> get hubNames {
    final names = <String>[];
    for (final h in hubs) {
      if (h.hubName.trim().isNotEmpty && !names.contains(h.hubName.trim())) {
        names.add(h.hubName.trim());
      }
    }
    for (final s in stations) {
      if (s.zone.trim().isNotEmpty && s.zone != 'Unassigned' && !names.contains(s.zone.trim())) {
        names.add(s.zone.trim());
      }
    }
    return names.isNotEmpty ? names : ['North', 'South', 'East', 'West'];
  }

  // Working Locations List
  final List<String> operationalLocations = [
    'Arani',
    'Chengam',
    'Chetpet',
    'Cheyyar',
    'Vannamkulam',
    'Devikapuram',
    'Jamunamarathur',
    'Kalambur',
    'Kalasapakkam',
    'Kannamangalam',
    'Polur',
    'Santhavasal',
  ];

  void _initStationsAndStaff() {
    // 1. Initial Admin Account (No demo employees)
    registeredEmployees.add(
      RegisteredEmployee(
        employeeId: 'ADMIN-01',
        fullName: 'System Administrator',
        mobileNumber: '9999999999',
        email: 'admin@kvm.com',
        password: 'Password123',
        isTemporaryPassword: false,
        passwordSetDate: DateTime.now(),
        onboardingStatus: 'VERIFIED',
        registeredAt: DateTime.now(),
      ),
    );

    // 2. Real Operational Stations in your specific Tamil Nadu / Tiruvannamalai region (all starting clean as Unassigned)
    final regionalLocations = [
      {'name': 'Arani Station Hub', 'code': 'MCH-ARN-01'},
      {'name': 'Chengam Town Station', 'code': 'MCH-CGM-01'},
      {'name': 'Chetpet Main Bus Stand', 'code': 'MCH-CPT-01'},
      {'name': 'Cheyyar SIPCOT Point', 'code': 'MCH-CYR-01'},
      {'name': 'Vannamkulam Junction Kiosk', 'code': 'MCH-VKL-01'},
      {'name': 'Devikapuram Temple Road', 'code': 'MCH-DVK-01'},
      {'name': 'Jamunamarathur Hills Depot', 'code': 'MCH-JMM-01'},
      {'name': 'Kalambur Market Yard', 'code': 'MCH-KLM-01'},
      {'name': 'Kalasapakkam Block Station', 'code': 'MCH-KLS-01'},
      {'name': 'Kannamangalam Bazaar Center', 'code': 'MCH-KMG-01'},
      {'name': 'Polur Town Bus Stand', 'code': 'MCH-PLR-01'},
      {'name': 'Santhavasal Forest Gate', 'code': 'MCH-STV-01'},
    ];

    for (int i = 0; i < regionalLocations.length; i++) {
      final loc = regionalLocations[i];
      final stnId = 'STN-${(i + 1).toString().padLeft(3, '0')}';

      stations.add(
        StationDutyLog(
          stationId: stnId,
          stationName: loc['name'] as String,
          machineCode: loc['code'] as String,
          employeeName: 'Unassigned',
          employeeId: '',
          isPresent: false,
          checkInTime: null,
          todayBottlesReceived: 0,
          todayBottlesPacked: 0,
          todayCratesPacked: 0,
          lastUpdatedTime: 'Ready for Shift',
        ),
      );
    }
  }

  StationDutyLog get activeStation {
    return stations.firstWhere(
      (s) => s.stationId == activeStationId,
      orElse: () => stations.first,
    );
  }

  void switchActiveStation(String stationId) {
    activeStationId = stationId;
    // Synchronize station employee name with logged-in employee if assigned
    final idx = stations.indexWhere((s) => s.stationId == stationId);
    if (idx != -1 && activeEmployeeName.isNotEmpty) {
      final current = stations[idx];
      stations[idx] = current.copyWith(
        employeeName: activeEmployeeName,
        employeeId: activeEmployeeId,
      );
    }
    notifyListeners();
  }

  String _normDigits(String raw) {
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.length > 10 && d.startsWith('91')) d = d.substring(2);
    return d;
  }

  RegisteredEmployee? findDuplicateByMobile(String mobile) {
    final norm = _normDigits(mobile);
    if (norm.isEmpty) return null;
    for (final e in registeredEmployees) {
      if (e.employeeId == 'ADMIN-01') continue;
      if (_normDigits(e.mobileNumber) == norm) return e;
    }
    return null;
  }

  RegisteredEmployee? findDuplicateByEmail(String email) {
    final norm = email.trim().toLowerCase();
    if (norm.isEmpty) return null;
    for (final e in registeredEmployees) {
      if (e.employeeId == 'ADMIN-01') continue;
      if (e.email.trim().toLowerCase() == norm) return e;
    }
    return null;
  }

  String _todayIstKey() {
    final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    return '${ist.year}-${ist.month.toString().padLeft(2, '0')}-${ist.day.toString().padLeft(2, '0')}';
  }

  bool isStationCheckedInToday(StationDutyLog stn) {
    if (!stn.isPresent) return false;
    if (activeEmployeeId.isNotEmpty &&
        stn.employeeId.isNotEmpty &&
        stn.employeeId.toUpperCase() != activeEmployeeId.toUpperCase()) {
      return false;
    }
    if (stn.checkInTime != null && stn.checkInTime!.isNotEmpty) {
      final parsed = DateTime.tryParse(stn.checkInTime!);
      if (parsed != null) {
        final ist = parsed.toUtc().add(const Duration(hours: 5, minutes: 30));
        final dateKey = '${ist.year}-${ist.month.toString().padLeft(2, '0')}-${ist.day.toString().padLeft(2, '0')}';
        return dateKey == _todayIstKey();
      }
    }
    return true;
  }

  Future<bool> shouldShowTodayCheckInPrompt(String empId) async {
    if (empId.isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastDate = prefs.getString('shift_checkin_prompt_date_$empId');
      return lastDate != _todayIstKey();
    } catch (_) {
      return false;
    }
  }

  Future<void> markTodayCheckInPromptShown(String empId) async {
    if (empId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('shift_checkin_prompt_date_$empId', _todayIstKey());
    } catch (_) {}
  }

  Future<void> _clearEmployeeFromOtherStationsLocal(String empId, String targetStationId) async {
    if (empId.isEmpty) return;
    final clearedStationIds = <String>[];
    for (int i = 0; i < stations.length; i++) {
      if (stations[i].stationId != targetStationId && stations[i].employeeId == empId) {
        clearedStationIds.add(stations[i].stationId);
        stations[i] = stations[i].copyWith(
          employeeName: 'Unassigned',
          employeeId: '',
          isPresent: false,
        );
      }
    }
    for (int i = 0; i < registeredEmployees.length; i++) {
      final emp = registeredEmployees[i];
      if (emp.employeeId != empId && emp.assignedStationId == targetStationId) {
        registeredEmployees[i] = emp.copyWith(
          assignedStationId: null,
          assignedStationName: 'Unassigned',
        );
      }
    }
    if (clearedStationIds.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        for (final oldId in clearedStationIds) {
          await prefs.setString('stn_emp_id_$oldId', '');
          await prefs.setString('stn_emp_name_$oldId', 'Unassigned');
        }
      } catch (_) {}
    }
  }

  void assignEmployeeToStation({required String empId, required String empName, required String stationId}) {
    activeEmployeeId = empId;
    activeEmployeeName = empName;
    activeStationId = stationId;

    // 1-to-1 cleanup: remove this employee from any previous station
    _clearEmployeeFromOtherStationsLocal(empId, stationId);

    final idx = stations.indexWhere((s) => s.stationId == stationId);
    if (idx != -1) {
      final current = stations[idx];
      stations[idx] = current.copyWith(
        employeeName: empName,
        employeeId: empId,
      );
    }

    // Bidirectional sync: also update the employee in registeredEmployees
    final empIdx = registeredEmployees.indexWhere((e) => e.employeeId == empId);
    if (empIdx != -1) {
      final stnName = idx != -1 ? stations[idx].stationName : 'Assigned Station';
      registeredEmployees[empIdx] = registeredEmployees[empIdx].copyWith(
        assignedStationId: stationId,
        assignedStationName: stnName,
      );
    }
    notifyListeners();
  }

  RegisteredEmployee? findEmployeeByLogin(String identifier, String password) {
    try {
      return registeredEmployees.firstWhere((e) =>
          (e.employeeId.toLowerCase() == identifier.trim().toLowerCase() ||
           e.email.toLowerCase() == identifier.trim().toLowerCase() ||
           e.mobileNumber.replaceAll(' ', '') == identifier.replaceAll(' ', '')) &&
          e.password == password);
    } catch (_) {
      return null;
    }
  }

  RegisteredEmployee? findEmployeeByEmail(String email) {
    try {
      return registeredEmployees.firstWhere((e) => e.email.toLowerCase() == email.trim().toLowerCase());
    } catch (_) {
      return null;
    }
  }

  void registerNewEmployee(RegisteredEmployee emp) {
    registeredEmployees.insert(0, emp);
    notifyListeners();
  }

  StationDutyLog addNewStationLocation({
    required String locationName,
    String? machineCode,
    String zone = 'North',
  }) {
    final newIndex = stations.length + 1;
    final stnId = 'STN-${newIndex.toString().padLeft(3, '0')}';
    
    // Auto-generate machine code if not provided (e.g. MCH-LOC-01)
    String code = machineCode?.trim() ?? '';
    if (code.isEmpty) {
      final words = locationName.trim().split(RegExp(r'\s+'));
      final prefix = words.first.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
      final shortPrefix = prefix.length >= 3 ? prefix.substring(0, 3) : prefix.padRight(3, 'X');
      code = 'MCH-$shortPrefix-01';
    }

    final newStation = StationDutyLog(
      stationId: stnId,
      stationName: locationName.trim(),
      machineCode: code,
      zone: zone,
      employeeName: 'Unassigned',
      employeeId: '',
      isPresent: false,
      checkInTime: null,
      todayBottlesReceived: 0,
      todayBottlesPacked: 0,
      todayCratesPacked: 0,
      lastUpdatedTime: 'New Station Added',
    );

    stations.add(newStation);
    if (!operationalLocations.contains(locationName.trim())) {
      operationalLocations.add(locationName.trim());
    }
    notifyListeners();
    return newStation;
  }

  Future<bool> deleteStation(String stationId) async {
    if (isSupervisorRestricted) return false;
    final success = await ApiService.deleteStation(stationId, hrmsRole: currentHrmsRole);
    if (!success) return false;
    stations.removeWhere((s) => s.stationId == stationId);
    for (int i = 0; i < registeredEmployees.length; i++) {
      if (registeredEmployees[i].assignedStationId == stationId) {
        registeredEmployees[i] = registeredEmployees[i].copyWith(
          assignedStationId: null,
          assignedStationName: 'Unassigned',
        );
      }
    }
    notifyListeners();
    return true;
  }

  RegisteredEmployee addEmployeeByAdmin({
    required String fullName,
    required String mobileNumber,
    required String email,
    required String assignedStationId,
    required String assignedStationName,
    String? machineCode,
    String? address,
    String role = 'employee',
    String assignedZone = 'North',
    String? serverEmployeeId,
    String? serverTempPassword,
  }) {
    final prefix = role == 'manager' ? 'MGR-' : (role == 'supervisor' ? 'SUP-' : 'EMP-');
    String generatedId;
    if (serverEmployeeId != null && serverEmployeeId.trim().isNotEmpty) {
      generatedId = serverEmployeeId.trim();
    } else {
      int maxNum = 100;
      for (final e in registeredEmployees) {
        if (e.employeeId.startsWith(prefix)) {
          final numPart = int.tryParse(e.employeeId.substring(prefix.length).replaceAll(RegExp(r'\D'), '')) ?? 0;
          if (numPart > maxNum) maxNum = numPart;
        }
      }
      generatedId = '$prefix${maxNum + 1}';
    }
    final generatedTempPassword = (serverTempPassword != null && serverTempPassword.isNotEmpty)
        ? serverTempPassword
        : 'Kvm@${DateTime.now().year}';

    final effZone = role == 'manager' ? 'ALL' : assignedZone;
    final effStnId = role == 'employee' ? assignedStationId : '';
    final effStnName = role == 'supervisor'
        ? '$effZone Zone'
        : (role == 'manager' ? 'All Zones (Manager)' : assignedStationName);

    final newEmployee = RegisteredEmployee(
      employeeId: generatedId,
      fullName: fullName.trim(),
      mobileNumber: mobileNumber.trim(),
      email: email.trim().isEmpty ? '${generatedId.toLowerCase()}@kvm.com' : email.trim(),
      role: role,
      assignedZone: effZone,
      assignedStationId: effStnId,
      assignedStationName: effStnName,
      password: generatedTempPassword,
      isTemporaryPassword: true,
      passwordSetDate: DateTime.now(),
      onboardingStatus: 'VERIFIED',
      registeredAt: DateTime.now(),
    );

    final normNewMobile = _normDigits(mobileNumber);
    registeredEmployees.removeWhere((e) =>
        e.employeeId == generatedId || (normNewMobile.isNotEmpty && _normDigits(e.mobileNumber) == normNewMobile));
    registeredEmployees.insert(0, newEmployee);

    if (role == 'employee' && assignedStationId.isNotEmpty) {
      // Clear previous assignments at destination station and update station's assigned worker
      _clearEmployeeFromOtherStationsLocal(generatedId, assignedStationId);
      final idx = stations.indexWhere((s) => s.stationId == assignedStationId);
      if (idx != -1) {
        final current = stations[idx];
        stations[idx] = current.copyWith(
          stationName: assignedStationName.trim(),
          machineCode: (machineCode != null && machineCode.trim().isNotEmpty) ? machineCode.trim() : current.machineCode,
          address: (address != null && address.trim().isNotEmpty) ? address.trim() : current.address,
          employeeName: fullName.trim(),
          employeeId: generatedId,
        );
      }
    }

    notifyListeners();
    return newEmployee;
  }

  Future<bool> updateStationDetails({
    required String stationId,
    required String stationName,
    required String machineCode,
    String? address,
    String? zone,
    String? employeeId,
    String? employeeName,
  }) async {
    final cleanName = stationName.trim();
    final cleanCode = machineCode.trim();
    final cleanAddr = address?.trim();
    final cleanZone = zone?.trim();
    final cleanEmpId = (employeeId != null && employeeId.isNotEmpty && employeeId != 'Unassigned') ? employeeId : '';
    final cleanEmpName = (employeeName != null && employeeName.isNotEmpty && employeeName != 'Unassigned') ? employeeName : 'Unassigned';

    // 1. Update in-memory stations list and enforce 1-to-1 employee assignment
    await _clearEmployeeFromOtherStationsLocal(cleanEmpId, stationId);
    final idx = stations.indexWhere((s) => s.stationId == stationId);
    if (idx != -1) {
      final current = stations[idx];
      stations[idx] = current.copyWith(
        stationName: cleanName,
        machineCode: cleanCode,
        address: cleanAddr,
        zone: (cleanZone != null && cleanZone.isNotEmpty) ? cleanZone : current.zone,
        employeeId: cleanEmpId,
        employeeName: cleanEmpName,
        lastUpdatedTime: 'Machine Updated',
      );
      if (cleanEmpId.isNotEmpty) {
        final empIdx = registeredEmployees.indexWhere((e) => e.employeeId == cleanEmpId);
        if (empIdx != -1) {
          registeredEmployees[empIdx] = registeredEmployees[empIdx].copyWith(
            assignedStationId: stationId,
            assignedStationName: cleanName,
          );
        }
      }
      notifyListeners();
    }

    // 2. Persist permanently to local device storage (SharedPreferences)
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('stn_name_$stationId', cleanName);
      await prefs.setString('stn_code_$stationId', cleanCode);
      if (cleanAddr != null) {
        await prefs.setString('stn_addr_$stationId', cleanAddr);
      }
      await prefs.setString('stn_emp_id_$stationId', cleanEmpId);
      await prefs.setString('stn_emp_name_$stationId', cleanEmpName);

      final editedIds = prefs.getStringList('edited_station_ids') ?? [];
      if (!editedIds.contains(stationId)) {
        editedIds.add(stationId);
        await prefs.setStringList('edited_station_ids', editedIds);
      }
    } catch (e) {
      debugPrint('[TrackerService] SharedPreferences station save error: $e');
    }

    // 3. Send update to Hostinger MySQL
    final success = await ApiService.updateStationDetails(
      stationId: stationId,
      stationName: cleanName,
      machineCode: cleanCode,
      address: cleanAddr,
      zone: cleanZone,
      employeeId: cleanEmpId,
      employeeName: cleanEmpName,
    );
    return success;
  }

  Future<bool> updatePasswordForEmployee(String empId, String newPassword) async {
    // 1. Update in local memory
    final idx = registeredEmployees.indexWhere((e) => e.employeeId == empId);
    if (idx != -1) {
      final current = registeredEmployees[idx];
      registeredEmployees[idx] = current.copyWith(
        password: newPassword,
        isTemporaryPassword: false,
        passwordSetDate: DateTime.now(),
      );
      notifyListeners();
    }

    // 2. Persist permanently to local device storage (SharedPreferences)
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('emp_password_$empId', newPassword);
      await prefs.setBool('emp_is_temp_$empId', false);
      await prefs.setString('emp_password_date_$empId', DateTime.now().toIso8601String());
    } catch (e) {
      debugPrint('[TrackerService] SharedPreferences error: $e');
    }

    // 3. Persist to Hostinger MySQL Database
    final success = await ApiService.updateEmployeePassword(empId, newPassword);
    return success;
  }

  Future<bool> deleteEmployee(String employeeId) async {
    final success = await ApiService.deleteEmployee(employeeId);
    registeredEmployees.removeWhere((e) => e.employeeId == employeeId);
    for (int i = 0; i < stations.length; i++) {
      if (stations[i].employeeId == employeeId) {
        stations[i] = stations[i].copyWith(
          employeeName: 'Unassigned',
          employeeId: '',
          isPresent: false,
          checkinLatitude: null,
          checkinLongitude: null,
          checkinAddress: null,
          lastUpdatedTime: 'Staff removed',
        );
      }
    }
    notifyListeners();
    return success;
  }

  void toggleAttendance() {
    final idx = stations.indexWhere((s) => s.stationId == activeStationId);
    if (idx != -1) {
      final current = stations[idx];
      final newPresence = !current.isPresent;
      stations[idx] = current.copyWith(
        isPresent: newPresence,
        checkInTime: newPresence ? 'Today, Live' : null,
        lastUpdatedTime: 'Just now',
      );
      notifyListeners();

      ApiService.sendAttendance(
        employeeId: activeEmployeeId.isNotEmpty ? activeEmployeeId : current.employeeId,
        employeeName: activeEmployeeName.isNotEmpty ? activeEmployeeName : current.employeeName,
        stationId: current.stationId,
        isPresent: newPresence,
      );
    }
  }

  Future<Map<String, dynamic>> checkInEmployeeWithLocation({
    required bool isPresent,
    String? statusOverride,
    double? latitude,
    double? longitude,
    String? address,
    String? selfieBase64,
    bool bypassGeofence = false,
  }) async {
    final idx = stations.indexWhere((s) => s.stationId == activeStationId);
    if (idx != -1) {
      final current = stations[idx];
      final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final hh = nowIst.hour > 12 ? nowIst.hour - 12 : (nowIst.hour == 0 ? 12 : nowIst.hour);
      final ampm = nowIst.hour >= 12 ? 'PM' : 'AM';
      final prettyIst = '${hh.toString().padLeft(2, '0')}:${nowIst.minute.toString().padLeft(2, '0')} $ampm IST';
      final isAuto12h = statusOverride == 'AUTO_CHECKOUT_12H';
      final isAutoGeo = statusOverride == 'AUTO_GEOFENCE_1KM';

      final res = await ApiService.sendAttendanceWithResult(
        employeeId: activeEmployeeId.isNotEmpty ? activeEmployeeId : current.employeeId,
        employeeName: activeEmployeeName.isNotEmpty ? activeEmployeeName : current.employeeName,
        stationId: current.stationId,
        isPresent: isPresent,
        statusOverride: statusOverride,
        latitude: latitude,
        longitude: longitude,
        locationName: address ?? current.stationName,
        selfieBase64: selfieBase64,
        bypassGeofence: bypassGeofence,
      );

      if (res['geofenceBlocked'] == true) {
        return res;
      }

      if (res['offline'] == true) {
        await _enqueueOfflineAction({
          'type': 'ATTENDANCE',
          'employeeId': activeEmployeeId.isNotEmpty ? activeEmployeeId : current.employeeId,
          'employeeName': activeEmployeeName.isNotEmpty ? activeEmployeeName : current.employeeName,
          'stationId': current.stationId,
          'isPresent': isPresent,
          'statusOverride': statusOverride,
          'latitude': latitude,
          'longitude': longitude,
          'locationName': address ?? current.stationName,
          'selfieBase64': selfieBase64,
        });
      }

      stations[idx] = current.copyWith(
        isPresent: isPresent,
        checkInTime: isPresent ? DateTime.now().toIso8601String() : null,
        lastCheckinAt: isPresent ? prettyIst : current.lastCheckinAt,
        missedCheckout: isAuto12h ? true : false,
        checkinLatitude: latitude,
        checkinLongitude: longitude,
        checkinAddress: address,
        lastUpdatedTime: isPresent
            ? 'Checked In • $prettyIst'
            : (isAuto12h
                ? 'Auto Check-Out (12h)'
                : (isAutoGeo ? 'Auto Shift End (>1 km) • $prettyIst' : 'Checked Out • $prettyIst')),
      );
      notifyListeners();

      try {
        final prefs = await SharedPreferences.getInstance();
        if (isPresent) {
          await prefs.setInt('shift_checkin_epoch', DateTime.now().millisecondsSinceEpoch);
        } else {
          await prefs.remove('shift_checkin_epoch');
        }
      } catch (_) {}

      return res;
    }
    return {'success': false, 'error': 'Active station not found'};
  }

  /// Checks if the active employee shift exceeded 12 hours without manual checkout.
  Future<bool> check12HourAutoCheckout() async {
    try {
      if (currentRole != 'employee' || activeEmployeeId.isEmpty) return false;
      final prefs = await SharedPreferences.getInstance();
      final startedMs = prefs.getInt('shift_checkin_epoch');
      if (startedMs == null) return false;
      final elapsed = DateTime.now().millisecondsSinceEpoch - startedMs;
      if (elapsed >= const Duration(hours: 12).inMilliseconds) {
        await checkInEmployeeWithLocation(
          isPresent: false,
          statusOverride: 'AUTO_CHECKOUT_12H',
        );
        await clearLoginSession();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> addBottlesDamaged({
    required int count,
    required String reason,
    String notes = '',
  }) async {
    final idx = stations.indexWhere((s) => s.stationId == activeStationId);
    if (idx != -1) {
      final current = stations[idx];
      final logId = 'DMG-${DateTime.now().millisecondsSinceEpoch}';
      stations[idx] = current.copyWith(
        todayBottlesDamaged: current.todayBottlesDamaged + count,
        lastUpdatedTime: 'Damaged Logged',
      );
      recentDutyLogs.insert(
        0,
        DailyDutyLogEntry(
          id: logId,
          stationId: current.stationId,
          machineCode: current.machineCode,
          employeeName: current.employeeName,
          employeeId: current.employeeId,
          entryType: 'DAMAGED',
          bottleCount: count,
          vendorName: reason,
          vehicleOrDriver: notes,
          timestamp: 'Just now (${current.stationName})',
        ),
      );
      notifyListeners();

      final empId = activeEmployeeId.isNotEmpty ? activeEmployeeId : current.employeeId;
      await ApiService.postDamagedBottles(
        stationId: current.stationId,
        employeeId: empId,
        bottleCount: count,
        reason: reason,
        notes: notes,
        logId: logId,
      );
    }
  }

  Future<bool> settleCashExchange(String exchangeId) async {
    final ok = await ApiService.postCashSettle(exchangeId);
    final idx = cashExchanges.indexWhere((c) => c.id == exchangeId);
    if (idx != -1) {
      final cur = cashExchanges[idx];
      cashExchanges[idx] = ManualCashExchangeRecord(
        id: cur.id,
        stationId: cur.stationId,
        stationName: cur.stationName,
        machineCode: cur.machineCode,
        employeeName: cur.employeeName,
        employeeId: cur.employeeId,
        bottlesCollected: cur.bottlesCollected,
        cashPaidToCustomer: cur.cashPaidToCustomer,
        isDepositedIntoMachine: cur.isDepositedIntoMachine,
        isDigitallyReimbursed: true,
        note: cur.note,
        timestamp: cur.timestamp,
        createdAt: cur.createdAt,
      );
      notifyListeners();
    }
    return ok;
  }

  Future<void> addBottlesReceived(int count) async {
    final idx = stations.indexWhere((s) => s.stationId == activeStationId);
    if (idx != -1) {
      final current = stations[idx];
      final logId = 'LOG-${DateTime.now().millisecondsSinceEpoch}';
      final newTotal = current.todayBottlesReceived + count;
      stations[idx] = current.copyWith(
        todayBottlesReceived: newTotal,
        lastUpdatedTime: 'Just now',
      );

      recentDutyLogs.insert(
        0,
        DailyDutyLogEntry(
          id: logId,
          stationId: current.stationId,
          machineCode: current.machineCode,
          employeeName: current.employeeName,
          employeeId: current.employeeId,
          entryType: 'RECEIVED',
          bottleCount: count,
          timestamp: 'Just now (${current.stationName})',
        ),
      );

      // 1. Persist locally to SharedPreferences
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('stn_recv_${current.stationId}', newTotal);
      } catch (e) {
        debugPrint('[TrackerService] local save bottle count error: $e');
      }

      notifyListeners();

      // 2. Sync to Hostinger MySQL Database via ApiService
      try {
        final empId = activeEmployeeId.isNotEmpty ? activeEmployeeId : current.employeeId;
        final ok = await ApiService.postBottlesReceived(
          stationId: current.stationId,
          employeeId: empId,
          bottleCount: count,
          logId: logId,
        );
        if (!ok) {
          await _enqueueOfflineAction({
            'type': 'RECEIVED',
            'stationId': current.stationId,
            'employeeId': empId,
            'bottleCount': count,
          });
        }
      } catch (e) {
        debugPrint('[TrackerService] cloud sync bottle count error: $e');
      }
    }
  }

  Future<void> addBottlesPacked(int bottleCount, int crateCount, {String? vendor, String? driver}) async {
    final idx = stations.indexWhere((s) => s.stationId == activeStationId);
    if (idx != -1) {
      final current = stations[idx];
      final logId = 'PACK-${DateTime.now().millisecondsSinceEpoch}';
      final newBottlesTotal = current.todayBottlesPacked + bottleCount;
      final newCratesTotal = current.todayCratesPacked + crateCount;

      stations[idx] = current.copyWith(
        todayBottlesPacked: newBottlesTotal,
        todayCratesPacked: newCratesTotal,
        lastUpdatedTime: 'Just now',
      );

      recentDutyLogs.insert(
        0,
        DailyDutyLogEntry(
          id: logId,
          stationId: current.stationId,
          machineCode: current.machineCode,
          employeeName: current.employeeName,
          employeeId: current.employeeId,
          entryType: 'PACKED',
          bottleCount: bottleCount,
          crateCount: crateCount,
          vendorName: vendor ?? 'EcoRecycle Logistics',
          vehicleOrDriver: driver ?? 'Scheduled Vendor Truck',
          timestamp: 'Just now (${current.stationName})',
        ),
      );

      // 1. Persist locally to SharedPreferences
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('stn_pack_${current.stationId}', newBottlesTotal);
        await prefs.setInt('stn_crates_${current.stationId}', newCratesTotal);
      } catch (e) {
        debugPrint('[TrackerService] local save packed count error: $e');
      }

      notifyListeners();

      // 2. Sync to Hostinger MySQL Database via ApiService
      try {
        final empId = activeEmployeeId.isNotEmpty ? activeEmployeeId : current.employeeId;
        final ok = await ApiService.postBottlesPacked(
          stationId: current.stationId,
          employeeId: empId,
          bottleCount: bottleCount,
          crateCount: crateCount,
          vendorName: vendor ?? 'EcoRecycle Logistics',
          driverOrVehicle: driver ?? 'Scheduled Vendor Truck',
          logId: logId,
        );
        if (!ok) {
          await _enqueueOfflineAction({
            'type': 'PACKED',
            'stationId': current.stationId,
            'employeeId': empId,
            'bottleCount': bottleCount,
            'crateCount': crateCount,
            'vendorName': vendor ?? 'EcoRecycle Logistics',
            'driverOrVehicle': driver ?? 'Scheduled Vendor Truck',
          });
        }
      } catch (e) {
        debugPrint('[TrackerService] cloud sync packed count error: $e');
      }
    }
  }

  void recordTruckLoading(TruckLoadingRecord record) {
    truckDispatches.insert(0, record);

    final sIdx = stations.indexWhere((s) => s.stationId == record.stationId);
    if (sIdx != -1) {
      stations[sIdx] = stations[sIdx].copyWith(
        todayBottlesDispatched: stations[sIdx].todayBottlesDispatched + record.totalBottlesLoaded,
        todayCratesDispatched: stations[sIdx].todayCratesDispatched + record.packagesCount,
        lastUpdatedTime: 'Truck Dispatched',
      );
    }

    recentDutyLogs.insert(
      0,
      DailyDutyLogEntry(
        id: record.loadingId,
        stationId: record.stationId,
        machineCode: record.machineCode,
        employeeName: record.employeeName,
        employeeId: record.employeeId,
        entryType: 'TRUCK_LOADED',
        bottleCount: record.totalBottlesLoaded,
        crateCount: record.packagesCount,
        vendorName: record.vendorName,
        vehicleOrDriver: '${record.driverName} (${record.truckVehicleNumber})',
        timestamp: 'Just now',
      ),
    );

    notifyListeners();

    ApiService.postTruckLoading(
      stationId: record.stationId,
      machineCode: record.machineCode,
      employeeId: record.employeeId,
      employeeName: record.employeeName,
      vendorName: record.vendorName,
      packagesCount: record.packagesCount,
      totalBottlesLoaded: record.totalBottlesLoaded,
      truckVehicleNumber: record.truckVehicleNumber,
      driverName: record.driverName,
      driverMobile: record.driverMobile,
    ).then((ok) {
      if (!ok) {
        _enqueueOfflineAction({
          'type': 'TRUCK_LOADED',
          'stationId': record.stationId,
          'machineCode': record.machineCode,
          'employeeId': record.employeeId,
          'employeeName': record.employeeName,
          'vendorName': record.vendorName,
          'packagesCount': record.packagesCount,
          'totalBottlesLoaded': record.totalBottlesLoaded,
          'truckVehicleNumber': record.truckVehicleNumber,
          'driverName': record.driverName,
          'driverMobile': record.driverMobile,
        });
      }
    });
  }

  void recordCashExchange(ManualCashExchangeRecord exchange) {
    cashExchanges.insert(0, exchange);

    // Cash payout bottles are already part of the machine's counter (1. Bottles Received);
    // do not add them again to todayBottlesReceived to prevent double-counting.

    // Add to shift timeline feed
    recentDutyLogs.insert(
      0,
      DailyDutyLogEntry(
        id: exchange.id,
        stationId: exchange.stationId,
        machineCode: exchange.machineCode,
        employeeName: exchange.employeeName,
        employeeId: exchange.employeeId,
        entryType: 'CASH_EXCHANGE',
        bottleCount: exchange.bottlesCollected,
        vendorName: 'Manual Cash: ₹${exchange.cashPaidToCustomer.toStringAsFixed(0)} (Fed to ${exchange.machineCode})',
        vehicleOrDriver: exchange.isDigitallyReimbursed ? 'Reimbursed Digitally ✓' : 'Reimbursement Pending',
        timestamp: exchange.timestamp,
      ),
    );

    notifyListeners();

    ApiService.postCashExchange(
      stationId: exchange.stationId,
      machineCode: exchange.machineCode,
      employeeId: exchange.employeeId,
      employeeName: exchange.employeeName,
      cashPaidToCustomer: exchange.cashPaidToCustomer,
      bottlesCollected: exchange.bottlesCollected,
    ).then((ok) {
      if (!ok) {
        _enqueueOfflineAction({
          'type': 'CASH_EXCHANGE',
          'stationId': exchange.stationId,
          'machineCode': exchange.machineCode,
          'employeeId': exchange.employeeId,
          'employeeName': exchange.employeeName,
          'cashPaidToCustomer': exchange.cashPaidToCustomer,
          'bottlesCollected': exchange.bottlesCollected,
        });
      }
    });
  }

  void reportMachineFault({
    required String stationId,
    required String faultType,
    String? notes,
  }) {
    final idx = stations.indexWhere((s) => s.stationId == stationId);
    if (idx != -1) {
      final stn = stations[idx];
      final now = DateTime.now();
      final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      stations[idx] = stn.copyWith(
        faultStatus: 'FAULT',
        faultType: faultType,
        faultNotes: notes?.trim().isNotEmpty == true ? notes!.trim() : null,
        lastUpdatedTime: 'Just now',
      );
      faultLogs.insert(
        0,
        MachineFaultRecord(
          id: 'FLT-${now.millisecondsSinceEpoch}',
          stationId: stn.stationId,
          stationName: stn.stationName,
          machineCode: stn.machineCode,
          reportedByName: stn.employeeName.isNotEmpty ? stn.employeeName : 'Field Worker',
          reportedById: stn.employeeId.isNotEmpty ? stn.employeeId : 'N/A',
          faultType: faultType,
          notes: notes?.trim() ?? '',
          timestamp: timeStr,
          status: 'OPEN',
        ),
      );
      notifyListeners();
      ApiService.reportMachineFault(
        stationId: stn.stationId,
        stationName: stn.stationName,
        machineCode: stn.machineCode,
        reportedByName: stn.employeeName.isNotEmpty ? stn.employeeName : 'Field Worker',
        reportedById: stn.employeeId.isNotEmpty ? stn.employeeId : 'N/A',
        faultType: faultType,
        notes: notes?.trim() ?? '',
        timestamp: timeStr,
      );
    }
  }

  void resolveMachineFault(String stationId) {
    final idx = stations.indexWhere((s) => s.stationId == stationId);
    if (idx != -1) {
      stations[idx] = stations[idx].copyWith(
        faultStatus: 'OPERATIONAL',
        faultType: '',
        faultNotes: '',
        lastUpdatedTime: 'Just now',
      );
      for (int i = 0; i < faultLogs.length; i++) {
        if (faultLogs[i].stationId == stationId && faultLogs[i].status == 'OPEN') {
          faultLogs[i] = faultLogs[i].copyWith(status: 'RESOLVED');
        }
      }
      notifyListeners();
      ApiService.resolveMachineFault(stationId);
    }
  }

  Future<bool> resetDailyStationCounters() async {
    final ok = await ApiService.resetDailyCounters(hrmsRole: currentHrmsRole);
    try {
      final prefs = await SharedPreferences.getInstance();
      for (int i = 0; i < stations.length; i++) {
        final s = stations[i];
        stations[i] = s.copyWith(
          todayBottlesReceived: 0,
          todayBottlesPacked: 0,
          todayCratesPacked: 0,
          lastUpdatedTime: 'Ready for Shift',
        );
        await prefs.remove('stn_recv_${s.stationId}');
        await prefs.remove('stn_pack_${s.stationId}');
        await prefs.remove('stn_crates_${s.stationId}');
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[TrackerService] resetDailyStationCounters error: $e');
    }
    return ok;
  }

  // --- v1.2.0 Leave Management, Activity Feed, Operator GPS & Customer Complaints ---

  String _todayIsoDate() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  bool hasApprovedLeaveToday(String employeeId) {
    if (employeeId.trim().isEmpty) return false;
    final today = _todayIsoDate();
    return leaveRequests.any((l) =>
        l.employeeId == employeeId &&
        l.status == 'APPROVED' &&
        l.startDate.compareTo(today) <= 0 &&
        l.endDate.compareTo(today) >= 0);
  }

  List<LeaveRequestRecord> get visibleLeaveRequests {
    if (isSupervisorRestricted) {
      return leaveRequests
          .where((l) =>
              l.employeeId == activeEmployeeId ||
              matchesSupervisorHub(l.zone))
          .toList();
    }
    return leaveRequests;
  }

  int get pendingApprovalsCount {
    return visibleLeaveRequests.where((l) {
      if (l.status != 'PENDING') return false;
      if (isSupervisorRestricted) {
        return l.role.toLowerCase() == 'employee';
      }
      return true;
    }).length;
  }

  List<CustomerFeedbackRecord> get visibleCustomerFeedbacks {
    if (isSupervisorRestricted) {
      return customerFeedbacks
          .where((f) => matchesSupervisorHub(f.zone))
          .toList();
    }
    return customerFeedbacks;
  }

  int get openComplaintsCount {
    return visibleCustomerFeedbacks
        .where((f) => f.status == 'OPEN' && f.feedbackType == 'COMPLAINT')
        .length;
  }

  List<ActivityNotificationRecord> get visibleActivityNotifications {
    if (isSupervisorRestricted) {
      return activityNotifications
          .where((n) => matchesSupervisorHub(n.zone) || n.zone == 'ALL')
          .toList();
    }
    return activityNotifications;
  }

  Future<void> refreshLeaves({String? employeeId}) async {
    final zoneParam = isSupervisorRestricted && currentHrmsZone != 'ALL' ? currentHrmsZone : null;
    final list = await ApiService.fetchLeaveRequests(employeeId: employeeId, zone: employeeId != null ? null : zoneParam);
    if (list != null) {
      leaveRequests
        ..clear()
        ..addAll(list);
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> applyLeave({
    required String leaveType,
    required String startDate,
    required String endDate,
    required int totalDays,
    required String reason,
  }) async {
    final stn = stations.where((s) => s.stationId == activeStationId).firstOrNull;
    final res = await ApiService.applyLeave(
      employeeId: activeEmployeeId,
      employeeName: activeEmployeeName,
      role: currentHrmsRole == 'supervisor' ? 'Supervisor' : 'Employee',
      zone: currentHrmsRole == 'supervisor'
          ? (currentHrmsZone != 'ALL' ? currentHrmsZone : 'Unassigned')
          : (stn?.zone ?? 'Unassigned'),
      stationId: currentHrmsRole == 'supervisor' ? '' : (stn?.stationId ?? activeStationId),
      stationName: currentHrmsRole == 'supervisor' ? 'Zonal Supervision' : (stn?.stationName ?? ''),
      leaveType: leaveType,
      startDate: startDate,
      endDate: endDate,
      totalDays: totalDays,
      reason: reason,
    );
    if (res['success'] == true) {
      await refreshLeaves(employeeId: currentHrmsRole == 'employee' ? activeEmployeeId : null);
      await refreshActivityNotifications();
    }
    return res;
  }

  Future<Map<String, dynamic>> reviewLeave({
    required String leaveId,
    required String status,
    String reviewNote = '',
  }) async {
    final res = await ApiService.reviewLeaveRequest(
      leaveId: leaveId,
      status: status,
      reviewerId: activeEmployeeId,
      reviewerName: activeEmployeeName,
      reviewerRole: currentHrmsRole,
      reviewNote: reviewNote,
    );
    if (res['success'] == true) {
      await refreshLeaves();
      await refreshActivityNotifications();
    }
    return res;
  }

  Future<void> refreshFeedbacks() async {
    final zoneParam = isSupervisorRestricted && currentHrmsZone != 'ALL' ? currentHrmsZone : null;
    final list = await ApiService.fetchCustomerFeedbacks(zone: zoneParam);
    if (list != null) {
      customerFeedbacks
        ..clear()
        ..addAll(list);
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> submitCustomerFeedback({
    required String stationId,
    required String feedbackType,
    required String category,
    required String severity,
    String customerName = '',
    String customerMobile = '',
    required String notes,
  }) async {
    final stn = stations.where((s) => s.stationId == stationId).firstOrNull;
    final res = await ApiService.submitCustomerFeedback(
      stationId: stationId,
      stationName: stn?.stationName ?? stationId,
      machineCode: stn?.machineCode ?? '',
      zone: stn?.zone ?? 'North',
      employeeId: activeEmployeeId,
      employeeName: activeEmployeeName,
      feedbackType: feedbackType,
      category: category,
      severity: severity,
      customerName: customerName,
      customerMobile: customerMobile,
      notes: notes,
    );
    if (res['success'] == true) {
      await refreshFeedbacks();
      await refreshActivityNotifications();
    }
    return res;
  }

  Future<bool> resolveCustomerFeedback({
    required String feedbackId,
    String resolutionNote = '',
  }) async {
    final ok = await ApiService.resolveCustomerFeedback(
      feedbackId: feedbackId,
      resolvedBy: activeEmployeeName.isNotEmpty ? activeEmployeeName : activeEmployeeId,
      resolutionNote: resolutionNote,
      zone: isSupervisorRestricted ? currentHrmsZone : 'ALL',
    );
    if (ok) {
      await refreshFeedbacks();
      await refreshActivityNotifications();
    }
    return ok;
  }

  Future<void> refreshActivityNotifications() async {
    final zoneParam = isSupervisorRestricted && currentHrmsZone != 'ALL' ? currentHrmsZone : null;
    final list = await ApiService.fetchActivityNotifications(zone: zoneParam);
    if (list != null) {
      activityNotifications
        ..clear()
        ..addAll(list);
      notifyListeners();
    }
  }

  Future<void> sendOperatorGpsPing({
    required double latitude,
    required double longitude,
    String eventType = 'PING',
  }) async {
    if (activeEmployeeId.isEmpty || currentHrmsRole != 'employee') return;
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final idx = stations.indexWhere((s) => s.stationId == activeStationId);
    if (idx != -1) {
      stations[idx] = stations[idx].copyWith(
        checkinLatitude: latitude,
        checkinLongitude: longitude,
        lastGpsAt: timeStr,
      );
      notifyListeners();
    }
    await ApiService.postOperatorLocationPing(
      employeeId: activeEmployeeId,
      employeeName: activeEmployeeName,
      stationId: activeStationId,
      latitude: latitude,
      longitude: longitude,
      eventType: eventType,
    );
  }

  // --- Dynamic Hubs Management & Readings Edit/Delete (v1.2.0+) ---

  Future<void> refreshHubs() async {
    final cloud = await ApiService.fetchHubs();
    if (cloud != null) {
      hubs
        ..clear()
        ..addAll(cloud);
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> createHub(String hubName, {String description = ''}) async {
    final res = await ApiService.createHub(
      hubName: hubName,
      description: description,
      hrmsRole: currentHrmsRole,
    );
    if (res['success'] == true) {
      await refreshHubs();
    }
    return res;
  }

  Future<Map<String, dynamic>> renameHub({
    required String hubId,
    required String oldName,
    required String newName,
    String description = '',
  }) async {
    final res = await ApiService.updateHub(
      hubId: hubId,
      oldName: oldName,
      newName: newName,
      description: description,
      hrmsRole: currentHrmsRole,
    );
    if (res['success'] == true) {
      for (int i = 0; i < stations.length; i++) {
        if (stations[i].zone.toLowerCase() == oldName.toLowerCase()) {
          stations[i] = stations[i].copyWith(zone: newName);
        }
      }
      for (int i = 0; i < registeredEmployees.length; i++) {
        if (registeredEmployees[i].assignedZone.toLowerCase() == oldName.toLowerCase()) {
          registeredEmployees[i] = registeredEmployees[i].copyWith(
            assignedZone: newName,
            assignedStationName: registeredEmployees[i].role == 'supervisor'
                ? '$newName Hub'
                : registeredEmployees[i].assignedStationName,
          );
        }
      }
      if (currentHrmsZone.toLowerCase() == oldName.toLowerCase()) {
        currentHrmsZone = newName;
      }
      await refreshHubs();
      notifyListeners();
    }
    return res;
  }

  Future<Map<String, dynamic>> deleteHub({
    required String hubId,
    required String hubName,
    String reassignToHub = 'Unassigned',
  }) async {
    final res = await ApiService.deleteHub(
      hubId: hubId,
      hubName: hubName,
      reassignToHub: reassignToHub,
      hrmsRole: currentHrmsRole,
    );
    if (res['success'] == true) {
      for (int i = 0; i < stations.length; i++) {
        if (stations[i].zone.toLowerCase() == hubName.toLowerCase()) {
          stations[i] = stations[i].copyWith(zone: reassignToHub);
        }
      }
      await refreshHubs();
      notifyListeners();
    }
    return res;
  }

  Future<void> syncTodayStationDutyLogs() async {
    if (activeStationId.isEmpty) return;
    final rows = await ApiService.fetchTodayReadings(activeStationId);
    if (rows == null) return;
    for (final r in rows) {
      final id = (r['id'] ?? '').toString();
      if (id.isEmpty || recentDutyLogs.any((d) => d.id == id)) continue;
      recentDutyLogs.add(
        DailyDutyLogEntry(
          id: id,
          stationId: (r['stationId'] ?? activeStationId).toString(),
          machineCode: (r['machineCode'] ?? '').toString(),
          employeeName: (r['employeeName'] ?? '').toString(),
          employeeId: (r['employeeId'] ?? '').toString(),
          entryType: (r['entryType'] ?? 'RECEIVED').toString(),
          bottleCount: int.tryParse((r['bottleCount'] ?? 0).toString()) ?? 0,
          crateCount: int.tryParse((r['crateCount'] ?? 0).toString()) ?? 0,
          vendorName: (r['vendorName'] ?? '').toString(),
          vehicleOrDriver: (r['vehicleOrDriver'] ?? '').toString(),
          timestamp: (r['timestamp'] ?? '').toString(),
        ),
      );
    }
    notifyListeners();
  }

  Future<bool> updateDutyLogEntry({
    required DailyDutyLogEntry entry,
    required int newBottleCount,
    int newCrateCount = 0,
    String? newVendor,
    String? newNotes,
  }) async {
    final res = await ApiService.updateReadingEntry(
      logId: entry.id,
      bottleCount: newBottleCount,
      crateCount: newCrateCount,
      vendorName: newVendor ?? entry.vendorName ?? '',
      notes: newNotes ?? entry.vehicleOrDriver ?? '',
    );

    final logIdx = recentDutyLogs.indexWhere((d) => d.id == entry.id);
    if (logIdx != -1) {
      recentDutyLogs[logIdx] = DailyDutyLogEntry(
        id: entry.id,
        stationId: entry.stationId,
        machineCode: entry.machineCode,
        employeeName: entry.employeeName,
        employeeId: entry.employeeId,
        entryType: entry.entryType,
        bottleCount: newBottleCount,
        crateCount: newCrateCount,
        vendorName: newVendor ?? entry.vendorName,
        vehicleOrDriver: newNotes ?? entry.vehicleOrDriver,
        timestamp: entry.timestamp,
      );
    }

    final sIdx = stations.indexWhere((s) => s.stationId == entry.stationId);
    if (sIdx != -1) {
      final stn = stations[sIdx];
      final dBtl = newBottleCount - entry.bottleCount;
      final dCrt = newCrateCount - (entry.crateCount ?? 0);
      int recv = stn.todayBottlesReceived;
      int pack = stn.todayBottlesPacked;
      int crt = stn.todayCratesPacked;
      int dmg = stn.todayBottlesDamaged;

      if (entry.entryType == 'RECEIVED') {
        recv = (recv + dBtl).clamp(0, 999999);
      } else if (entry.entryType == 'PACKED') {
        pack = (pack + dBtl).clamp(0, 999999);
        crt = (crt + dCrt).clamp(0, 999999);
      } else if (entry.entryType == 'DAMAGED') {
        dmg = (dmg + dBtl).clamp(0, 999999);
      }
      stations[sIdx] = stn.copyWith(
        todayBottlesReceived: recv,
        todayBottlesPacked: pack,
        todayCratesPacked: crt,
        todayBottlesDamaged: dmg,
        lastUpdatedTime: 'Count Updated',
      );
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('stn_recv_${stn.stationId}', recv);
        await prefs.setInt('stn_pack_${stn.stationId}', pack);
        await prefs.setInt('stn_crates_${stn.stationId}', crt);
      } catch (_) {}
    }
    notifyListeners();
    return res['success'] == true;
  }

  Future<bool> deleteDutyLogEntry(DailyDutyLogEntry entry) async {
    final res = await ApiService.deleteReadingEntry(logId: entry.id);
    recentDutyLogs.removeWhere((d) => d.id == entry.id);

    final sIdx = stations.indexWhere((s) => s.stationId == entry.stationId);
    if (sIdx != -1) {
      final stn = stations[sIdx];
      int recv = stn.todayBottlesReceived;
      int pack = stn.todayBottlesPacked;
      int crt = stn.todayCratesPacked;
      int dmg = stn.todayBottlesDamaged;

      if (entry.entryType == 'RECEIVED') {
        recv = (recv - entry.bottleCount).clamp(0, 999999);
      } else if (entry.entryType == 'PACKED') {
        pack = (pack - entry.bottleCount).clamp(0, 999999);
        crt = (crt - (entry.crateCount ?? 0)).clamp(0, 999999);
      } else if (entry.entryType == 'DAMAGED') {
        dmg = (dmg - entry.bottleCount).clamp(0, 999999);
      }
      stations[sIdx] = stn.copyWith(
        todayBottlesReceived: recv,
        todayBottlesPacked: pack,
        todayCratesPacked: crt,
        todayBottlesDamaged: dmg,
        lastUpdatedTime: 'Entry Removed',
      );
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('stn_recv_${stn.stationId}', recv);
        await prefs.setInt('stn_pack_${stn.stationId}', pack);
        await prefs.setInt('stn_crates_${stn.stationId}', crt);
      } catch (_) {}
    }
    notifyListeners();
    return res['success'] == true;
  }

  Future<Map<String, dynamic>> updateEmployeeProfile({
    required String employeeId,
    required String fullName,
    required String mobileNumber,
    required String email,
    required String role,
    String assignedStationId = '',
    String assignedStationName = 'Unassigned',
    String assignedZone = 'North',
  }) async {
    final res = await ApiService.updateEmployeeDetails(
      employeeId: employeeId,
      fullName: fullName,
      mobileNumber: mobileNumber,
      email: email,
      role: role,
      assignedStationId: assignedStationId,
      assignedStationName: assignedStationName,
      assignedZone: assignedZone,
      hrmsRole: currentHrmsRole,
    );
    if (res['success'] == true) {
      final idx = registeredEmployees.indexWhere((e) => e.employeeId == employeeId);
      final effectiveZone = role == 'manager' ? 'ALL' : assignedZone;
      final effectiveStnId = role == 'employee' ? (assignedStationId.isNotEmpty ? assignedStationId : null) : null;
      final effectiveStnName = role == 'supervisor'
          ? 'Hubs: $assignedZone'
          : (role == 'manager' ? 'All Hubs (Manager)' : assignedStationName);
      if (idx != -1) {
        registeredEmployees[idx] = registeredEmployees[idx].copyWith(
          fullName: fullName,
          mobileNumber: mobileNumber,
          email: email,
          role: role,
          assignedZone: effectiveZone,
          assignedStationId: effectiveStnId,
          assignedStationName: effectiveStnName,
        );
      }
      // Clear any previous station binding for this staff member, and rebind if Field Operator
      await _clearEmployeeFromOtherStationsLocal(employeeId, effectiveStnId ?? '');
      if (role == 'employee' && effectiveStnId != null) {
        final sIdx = stations.indexWhere((s) => s.stationId == effectiveStnId);
        if (sIdx != -1) {
          stations[sIdx] = stations[sIdx].copyWith(
            employeeId: employeeId,
            employeeName: fullName,
          );
        }
      }
      notifyListeners();
    }
    return res;
  }
}

class MachineFaultRecord {
  final String id;
  final String stationId;
  final String stationName;
  final String machineCode;
  final String reportedByName;
  final String reportedById;
  final String faultType;
  final String notes;
  final String timestamp;
  final String status;

  MachineFaultRecord({
    required this.id,
    required this.stationId,
    required this.stationName,
    required this.machineCode,
    required this.reportedByName,
    required this.reportedById,
    required this.faultType,
    required this.notes,
    required this.timestamp,
    required this.status,
  });

  MachineFaultRecord copyWith({String? status}) {
    return MachineFaultRecord(
      id: id,
      stationId: stationId,
      stationName: stationName,
      machineCode: machineCode,
      reportedByName: reportedByName,
      reportedById: reportedById,
      faultType: faultType,
      notes: notes,
      timestamp: timestamp,
      status: status ?? this.status,
    );
  }
}
