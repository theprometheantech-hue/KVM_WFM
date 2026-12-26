// HTTP API Service for Cloud Sync (Works with Hostinger VPS, Railway, Render, or Localhost)
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/duty_log_model.dart';
import '../models/duty_feed_entry.dart';
import '../models/leave_and_activity_models.dart';

class ApiService {
  // Hostinger Subdomain Production URL
  static String baseUrl = 'https://wfm-api.e2s2.in/api';

  static void setServerUrl(String url) {
    baseUrl = url;
  }

  // 0. Admin Provisions New Employee directly (with optional machine customization)
  static Future<Map<String, dynamic>?> adminAddEmployee({
    required String fullName,
    required String mobileNumber,
    required String email,
    required String assignedStationId,
    required String assignedStationName,
    String? machineCode,
    String? address,
    String role = 'employee',
    String assignedZone = 'North',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/employee/admin-add'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fullName': fullName,
          'mobileNumber': mobileNumber,
          'email': email,
          'assignedStationId': assignedStationId,
          'assignedStationName': assignedStationName,
          'machineCode': machineCode,
          'address': address,
          'role': role,
          'assignedZone': assignedZone,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 409) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      debugPrint('[ApiService] adminAddEmployee error: $e');
      return null;
    }
  }

  // Update Machine Details & Location on Cloud
  static Future<bool> updateStationDetails({
    required String stationId,
    required String stationName,
    required String machineCode,
    String? address,
    String? zone,
    String? employeeId,
    String? employeeName,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/station/update'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'stationId': stationId,
          'stationName': stationName,
          'machineCode': machineCode,
          'address': address,
          if (zone != null && zone.isNotEmpty) 'zone': zone,
          'employeeId': employeeId,
          'employeeName': employeeName,
        }),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] updateStationDetails error: $e');
      return false;
    }
  }

  // Update Employee Permanent Password
  static Future<bool> updateEmployeePassword(String employeeId, String newPassword) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/employee/update-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'employeeId': employeeId,
          'password': newPassword,
        }),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] updateEmployeePassword error: $e');
      return false;
    }
  }

  // Add new station location
  static Future<Map<String, dynamic>?> addStationLocation({
    required String locationName,
    required String machineCode,
    String zone = 'North',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/station/add'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': locationName,
          'code': machineCode,
          'zone': zone,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 400 || response.statusCode == 409) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      debugPrint('[ApiService] addStationLocation error: $e');
      return null;
    }
  }

  // Delete station location
  static Future<bool> deleteStation(String stationId, {String hrmsRole = 'admin'}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/station/delete'),
        headers: {
          'Content-Type': 'application/json',
          'X-Hrms-Role': hrmsRole,
        },
        body: jsonEncode({'stationId': stationId}),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] deleteStation error: $e');
      return false;
    }
  }

  // Legacy compatibility stub
  static Future<Map<String, dynamic>?> submitEmployeeOnboarding({
    required String fullName,
    required String mobileNumber,
    required String email,
    required String residentialAddress,
    required List<String> documents,
  }) async {
    return adminAddEmployee(
      fullName: fullName,
      mobileNumber: mobileNumber,
      email: email,
      assignedStationId: 'STN-001',
      assignedStationName: residentialAddress,
    );
  }

  // 0B. Fetch all submitted applications from backend
  static Future<List<dynamic>?> fetchOnboardingApplications() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/employee/onboarding-list'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['applications'] as List<dynamic>?;
      }
      return null;
    } catch (e) {
      debugPrint('[ApiService] fetchOnboardingApplications error: $e');
      return null;
    }
  }

  // 0C. Approve / Verify Employee in backend
  static Future<bool> verifyEmployee(String employeeId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/employee/verify'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'employeeId': employeeId}),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  // 0D. Delete Employee from Hostinger Cloud Database & Unassign from Stations
  static Future<bool> deleteEmployee(String employeeId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/employee/delete'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'employeeId': employeeId}),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] deleteEmployee error: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>> sendAttendanceWithResult({
    required String employeeId,
    required String employeeName,
    required String stationId,
    required bool isPresent,
    String? statusOverride,
    double? latitude,
    double? longitude,
    String? locationName,
    String? selfieBase64,
    bool bypassGeofence = false,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/attendance/shift-checkin'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'employeeId': employeeId,
          'employeeName': employeeName,
          'machineId': stationId,
          'status': statusOverride ?? (isPresent ? 'ON_DUTY' : 'OFF_DUTY'),
          'latitude': latitude,
          'longitude': longitude,
          'locationName': locationName,
          if (selfieBase64 != null && selfieBase64.isNotEmpty) 'selfieBase64': selfieBase64,
          if (bypassGeofence) 'bypassGeofence': true,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      ).timeout(const Duration(seconds: 12));

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, ...Map<String, dynamic>.from(decoded)};
      }
      return {
        'success': false,
        ...Map<String, dynamic>.from(decoded),
      };
    } catch (e) {
      return {'success': false, 'offline': true, 'error': e.toString()};
    }
  }

  static Future<bool> sendAttendance({
    required String employeeId,
    required String employeeName,
    required String stationId,
    required bool isPresent,
    String? statusOverride,
    double? latitude,
    double? longitude,
    String? locationName,
  }) async {
    final res = await sendAttendanceWithResult(
      employeeId: employeeId,
      employeeName: employeeName,
      stationId: stationId,
      isPresent: isPresent,
      statusOverride: statusOverride,
      latitude: latitude,
      longitude: longitude,
      locationName: locationName,
    );
    return res['success'] == true;
  }

  // 2. Post Inflow: Customer Bottles Received to Cloud DB
  static Future<bool> postBottlesReceived({
    required String stationId,
    required String employeeId,
    required int bottleCount,
    String? logId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/readings'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          if (logId != null && logId.isNotEmpty) 'logId': logId,
          'machineId': stationId,
          'employeeId': employeeId,
          'entryType': 'RECEIVED',
          'cumulativeBilledCount': bottleCount,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  // 3. Post Outflow: Bottles & Crates Packed for Vendors to Cloud DB
  static Future<bool> postBottlesPacked({
    required String stationId,
    required String employeeId,
    required int bottleCount,
    required int crateCount,
    required String vendorName,
    required String driverOrVehicle,
    String? logId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/readings'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          if (logId != null && logId.isNotEmpty) 'logId': logId,
          'machineId': stationId,
          'employeeId': employeeId,
          'entryType': 'PACKED',
          'bottlesCollected': bottleCount,
          'cratesCount': crateCount,
          'vendorName': vendorName,
          'driverOrVehicle': driverOrVehicle,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  // 4. Fetch 100+ Live Stations for Supervisor Monitor
  static Future<List<StationDutyLog>?> fetchLiveFleet() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/fleet/overview'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> list = data['locations'] ?? [];
        return list.map((json) {
          return StationDutyLog(
            stationId: json['machineId'] ?? 'STN-001',
            stationName: json['locationName'] ?? 'Station',
            machineCode: json['machineCode'] ?? json['machineId'] ?? 'MCH-001',
            stateName: (json['stateName'] ?? 'Tamil Nadu').toString(),
            districtName: (json['districtName'] ?? 'Tiruvannamalai').toString(),
            zone: (json['zone'] ?? 'North').toString(),
            geofenceRadiusM: (json['geofenceRadiusM'] as num?)?.toInt() ?? 500,
            stationLatitude: json['stationLatitude'] != null ? (json['stationLatitude'] as num).toDouble() : null,
            stationLongitude: json['stationLongitude'] != null ? (json['stationLongitude'] as num).toDouble() : null,
            employeeName: json['assignedOperator'] ?? 'Unassigned',
            employeeId: json['employeeId'] ?? '',
            isPresent: json['isStaffPresent'] ?? false,
            checkInTime: json['checkInTime'],
            checkinLatitude: json['checkinLatitude'] != null ? (json['checkinLatitude'] as num).toDouble() : null,
            checkinLongitude: json['checkinLongitude'] != null ? (json['checkinLongitude'] as num).toDouble() : null,
            checkinAddress: json['checkinAddress'],
            address: json['address'],
            binCapacity: json['binCapacity'] ?? 500,
            todayBottlesReceived: json['todayTotalDeposited'] ?? 0,
            todayBottlesPacked: json['todayTotalDispatchedToVendor'] ?? 0,
            todayCratesPacked: ((json['todayTotalDispatchedToVendor'] ?? 0) ~/ 24),
            todayBottlesDamaged: json['todayBottlesDamaged'] ?? 0,
            todayBottlesDispatched: json['todayBottlesDispatched'] ?? 0,
            todayCratesDispatched: json['todayCratesDispatched'] ?? 0,
            missedCheckout: json['missedCheckout'] == true || json['missedCheckout'] == 1,
            lastCheckinAt: json['lastCheckinAt']?.toString(),
            lastGpsAt: json['lastGpsAt']?.toString(),
            lastUpdatedTime: (json['lastReadingTime'] ?? 'Live from Hostinger').toString(),
          );
        }).toList();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> reportMachineFault({
    required String stationId,
    required String stationName,
    required String machineCode,
    required String reportedByName,
    required String reportedById,
    required String faultType,
    required String notes,
    required String timestamp,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/report-fault'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'stationId': stationId,
          'stationName': stationName,
          'machineCode': machineCode,
          'reportedByName': reportedByName,
          'reportedById': reportedById,
          'faultType': faultType,
          'notes': notes,
          'timestamp': timestamp,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> resolveMachineFault(String stationId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/resolve-fault'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'stationId': stationId}),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchFaults() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/fleet/faults')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['faults'] != null) {
          return List<Map<String, dynamic>>.from(data['faults']);
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchEmployeeWorkTracks({
    required String employeeId,
    String period = 'today',
    String? startDate,
    String? endDate,
  }) async {
    try {
      var url = '$baseUrl/employee/daily-work?employeeId=$employeeId&period=$period';
      if (startDate != null && endDate != null) {
        url += '&startDate=$startDate&endDate=$endDate';
      }
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['logs'] != null) {
          return List<Map<String, dynamic>>.from(data['logs']);
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> postTruckLoading({
    required String stationId,
    required String machineCode,
    required String employeeId,
    required String employeeName,
    required String vendorName,
    required int packagesCount,
    required int totalBottlesLoaded,
    required String truckVehicleNumber,
    required String driverName,
    required String driverMobile,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/logistics/truck-loading'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'stationId': stationId,
          'machineCode': machineCode,
          'employeeId': employeeId,
          'employeeName': employeeName,
          'vendorName': vendorName,
          'packagesCount': packagesCount,
          'totalBottlesLoaded': totalBottlesLoaded,
          'truckVehicleNumber': truckVehicleNumber,
          'driverName': driverName,
          'driverMobile': driverMobile,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> postCashExchange({
    required String stationId,
    required String machineCode,
    required String employeeId,
    required String employeeName,
    required double cashPaidToCustomer,
    required int bottlesCollected,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/cash/exchange'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'stationId': stationId,
          'machineCode': machineCode,
          'employeeId': employeeId,
          'employeeName': employeeName,
          'cashPaidToCustomer': cashPaidToCustomer,
          'bottlesCollected': bottlesCollected,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchCashExchanges() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/cash/list')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['exchanges'] != null) {
          return List<Map<String, dynamic>>.from(data['exchanges']);
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> resetDailyCounters({String hrmsRole = 'admin'}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/reset-daily-counters'),
        headers: {
          'Content-Type': 'application/json',
          'X-Hrms-Role': hrmsRole,
        },
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> postDamagedBottles({
    required String stationId,
    required String employeeId,
    required int bottleCount,
    required String reason,
    String notes = '',
    String? logId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/readings'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          if (logId != null && logId.isNotEmpty) 'logId': logId,
          'machineId': stationId,
          'employeeId': employeeId,
          'entryType': 'DAMAGED',
          'bottlesCollected': bottleCount,
          'vendorName': reason,
          'driverOrVehicle': notes,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> postLoginTrack({
    required String employeeId,
    required String fullName,
    required String role,
    required String zone,
    String stationName = '',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/attendance/login-track'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'employeeId': employeeId,
          'fullName': fullName,
          'role': role,
          'zone': zone,
          if (stationName.isNotEmpty) 'stationName': stationName,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchLoginLogs({
    String? role,
    String? zone,
    String? date,
  }) async {
    try {
      final query = <String, String>{};
      if (role != null && role.isNotEmpty) query['role'] = role;
      if (zone != null && zone.isNotEmpty && zone.toUpperCase() != 'ALL') query['zone'] = zone;
      if (date != null && date.isNotEmpty) query['date'] = date;
      final uri = Uri.parse('$baseUrl/attendance/login-logs').replace(queryParameters: query.isEmpty ? null : query);
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['logs'] != null) {
          return List<Map<String, dynamic>>.from(data['logs']);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchShiftLogs({
    String? employeeId,
    String? zone,
    String? startDate,
    String? endDate,
  }) async {
    try {
      final query = <String, String>{};
      if (employeeId != null && employeeId.isNotEmpty) query['employeeId'] = employeeId;
      if (zone != null && zone.isNotEmpty && zone.toUpperCase() != 'ALL') query['zone'] = zone;
      if (startDate != null && startDate.isNotEmpty) query['startDate'] = startDate;
      if (endDate != null && endDate.isNotEmpty) query['endDate'] = endDate;
      final uri = Uri.parse('$baseUrl/attendance/shift-logs').replace(queryParameters: query.isEmpty ? null : query);
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['shifts'] != null) {
          return List<Map<String, dynamic>>.from(data['shifts']);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> fetchMonthlyLeaveSummary({
    required String month,
    String? employeeId,
    String? zone,
    int quota = 2,
  }) async {
    try {
      final query = <String, String>{
        'month': month,
        'quota': quota.toString(),
      };
      if (employeeId != null && employeeId.isNotEmpty) query['employeeId'] = employeeId;
      if (zone != null && zone.isNotEmpty && zone.toUpperCase() != 'ALL') query['zone'] = zone;
      final uri = Uri.parse('$baseUrl/leaves/monthly-summary').replace(queryParameters: query);
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          return Map<String, dynamic>.from(data);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> ackMissedCheckoutWarning(String employeeId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/attendance/ack-missed-warning'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'employeeId': employeeId}),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> postCashSettle(String exchangeId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/cash/settle'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'exchangeId': exchangeId}),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // --- v1.2.0 GPS Tracking, Leaves, Customer Feedback & Notifications ---

  static Future<bool> postOperatorLocationPing({
    required String employeeId,
    required String employeeName,
    required String stationId,
    required double latitude,
    required double longitude,
    String eventType = 'PING',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/attendance/location-ping'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'employeeId': employeeId,
          'employeeName': employeeName,
          'stationId': stationId,
          'latitude': latitude,
          'longitude': longitude,
          'eventType': eventType,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchOperatorLocationLogs({String? employeeId}) async {
    try {
      final query = employeeId != null && employeeId.isNotEmpty
          ? '?employeeId=${Uri.encodeComponent(employeeId)}'
          : '';
      final response = await http.get(
        Uri.parse('$baseUrl/attendance/location-logs$query'),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return (data['logs'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> applyLeave({
    required String employeeId,
    required String employeeName,
    required String role,
    required String zone,
    required String stationId,
    required String stationName,
    required String leaveType,
    required String startDate,
    required String endDate,
    required int totalDays,
    required String reason,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/leave/apply'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'employeeId': employeeId,
          'employeeName': employeeName,
          'role': role,
          'zone': zone,
          'stationId': stationId,
          'stationName': stationName,
          'leaveType': leaveType,
          'startDate': startDate,
          'endDate': endDate,
          'totalDays': totalDays,
          'reason': reason,
        }),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'leaveId': data['leaveId']};
      }
      return {'success': false, 'error': data['error'] ?? 'Failed to apply leave'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<List<LeaveRequestRecord>?> fetchLeaveRequests({String? employeeId, String? zone}) async {
    try {
      final params = <String>[];
      if (employeeId != null && employeeId.isNotEmpty) params.add('employeeId=${Uri.encodeComponent(employeeId)}');
      if (zone != null && zone.isNotEmpty && zone != 'ALL') params.add('zone=${Uri.encodeComponent(zone)}');
      final query = params.isEmpty ? '' : '?${params.join('&')}';
      final response = await http.get(
        Uri.parse('$baseUrl/leave/list$query'),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final list = data['leaves'] as List<dynamic>? ?? [];
        return list.map((e) => LeaveRequestRecord.fromJson(Map<String, dynamic>.from(e))).toList();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> reviewLeaveRequest({
    required String leaveId,
    required String status,
    required String reviewerId,
    required String reviewerName,
    required String reviewerRole,
    String reviewNote = '',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/leave/review'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'leaveId': leaveId,
          'status': status,
          'reviewerId': reviewerId,
          'reviewerName': reviewerName,
          'reviewerRole': reviewerRole,
          'reviewNote': reviewNote,
        }),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': data['error'] ?? 'Review blocked'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> submitCustomerFeedback({
    required String stationId,
    required String stationName,
    required String machineCode,
    required String zone,
    required String employeeId,
    required String employeeName,
    required String feedbackType,
    required String category,
    required String severity,
    String customerName = '',
    String customerMobile = '',
    required String notes,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/feedback/submit'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'stationId': stationId,
          'stationName': stationName,
          'machineCode': machineCode,
          'zone': zone,
          'employeeId': employeeId,
          'employeeName': employeeName,
          'feedbackType': feedbackType,
          'category': category,
          'severity': severity,
          'customerName': customerName,
          'customerMobile': customerMobile,
          'notes': notes,
        }),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'feedbackId': data['feedbackId']};
      }
      return {'success': false, 'error': data['error'] ?? 'Failed to submit feedback'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<List<CustomerFeedbackRecord>?> fetchCustomerFeedbacks({String? zone}) async {
    try {
      final query = zone != null && zone.isNotEmpty && zone != 'ALL'
          ? '?zone=${Uri.encodeComponent(zone)}'
          : '';
      final response = await http.get(
        Uri.parse('$baseUrl/feedback/list$query'),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final list = data['feedbacks'] as List<dynamic>? ?? [];
        return list.map((e) => CustomerFeedbackRecord.fromJson(Map<String, dynamic>.from(e))).toList();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> resolveCustomerFeedback({
    required String feedbackId,
    required String resolvedBy,
    String resolutionNote = '',
    String zone = 'ALL',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/feedback/resolve'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'feedbackId': feedbackId,
          'resolvedBy': resolvedBy,
          'resolutionNote': resolutionNote,
          'zone': zone,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<ActivityNotificationRecord>?> fetchActivityNotifications({String? zone}) async {
    try {
      final query = zone != null && zone.isNotEmpty && zone != 'ALL'
          ? '?zone=${Uri.encodeComponent(zone)}'
          : '';
      final response = await http.get(
        Uri.parse('$baseUrl/notifications/feed$query'),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final list = data['notifications'] as List<dynamic>? ?? [];
        return list.map((e) => ActivityNotificationRecord.fromJson(Map<String, dynamic>.from(e))).toList();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // --- Dynamic Hubs CRUD & Readings Edit/Delete (v1.2.0+) ---

  static Future<List<HubRecord>?> fetchHubs() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/hubs/list')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final list = data['hubs'] as List<dynamic>? ?? [];
        return list.map((e) => HubRecord.fromJson(Map<String, dynamic>.from(e))).toList();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> createHub({
    required String hubName,
    String description = '',
    String hrmsRole = 'admin',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/hubs/create'),
        headers: {'Content-Type': 'application/json', 'X-Hrms-Role': hrmsRole},
        body: jsonEncode({'hubName': hubName, 'description': description}),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'hub': data['hub']};
      }
      return {'success': false, 'error': data['error'] ?? 'Failed to create hub'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> updateHub({
    required String hubId,
    required String oldName,
    required String newName,
    String description = '',
    String hrmsRole = 'admin',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/hubs/update'),
        headers: {'Content-Type': 'application/json', 'X-Hrms-Role': hrmsRole},
        body: jsonEncode({
          'hubId': hubId,
          'oldName': oldName,
          'newName': newName,
          'description': description,
        }),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) return {'success': true};
      return {'success': false, 'error': data['error'] ?? 'Failed to update hub'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> deleteHub({
    required String hubId,
    required String hubName,
    String reassignToHub = 'Unassigned',
    String hrmsRole = 'admin',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/hubs/delete'),
        headers: {'Content-Type': 'application/json', 'X-Hrms-Role': hrmsRole},
        body: jsonEncode({
          'hubId': hubId,
          'hubName': hubName,
          'reassignToHub': reassignToHub,
        }),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) return {'success': true};
      return {'success': false, 'error': data['error'] ?? 'Failed to delete hub'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchTodayReadings(String stationId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/fleet/readings/today?stationId=${Uri.encodeComponent(stationId)}'),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return (data['logs'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> updateReadingEntry({
    required String logId,
    required int bottleCount,
    int crateCount = 0,
    String vendorName = '',
    String notes = '',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/readings/update'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'logId': logId,
          'bottleCount': bottleCount,
          'crateCount': crateCount,
          'vendorName': vendorName,
          'notes': notes,
        }),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) return {'success': true, 'stationTotals': data['stationTotals']};
      return {'success': false, 'error': data['error'] ?? 'Failed to update reading'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> deleteReadingEntry({
    required String logId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/readings/delete'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'logId': logId}),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) return {'success': true, 'stationTotals': data['stationTotals']};
      return {'success': false, 'error': data['error'] ?? 'Failed to delete reading'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> updateEmployeeDetails({
    required String employeeId,
    required String fullName,
    required String mobileNumber,
    required String email,
    required String role,
    String assignedStationId = '',
    String assignedStationName = 'Unassigned',
    String assignedZone = 'North',
    String hrmsRole = 'admin',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/employee/update'),
        headers: {'Content-Type': 'application/json', 'X-Hrms-Role': hrmsRole},
        body: jsonEncode({
          'employeeId': employeeId,
          'fullName': fullName,
          'mobileNumber': mobileNumber,
          'email': email,
          'role': role,
          'assignedStationId': assignedStationId,
          'assignedStationName': assignedStationName,
          'assignedZone': assignedZone,
        }),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        return {'success': true, 'employee': data['employee']};
      }
      return {'success': false, 'error': data['error'] ?? 'Failed to update employee'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>?> fetchHierarchy() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/hierarchy')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) return Map<String, dynamic>.from(data);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchHolidays() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/attendance/holidays')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['holidays'] != null) {
          return List<Map<String, dynamic>>.from(data['holidays']);
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> saveHoliday({
    required String holidayDate,
    required String title,
    String stateName = 'ALL',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/attendance/holidays'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'holidayDate': holidayDate,
          'title': title,
          'stateName': stateName,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> correctAttendance({
    required String shiftDate,
    required String employeeId,
    required String employeeName,
    required String stationId,
    required String originalStatus,
    required String newStatus,
    String? correctedCheckIn,
    String? correctedCheckOut,
    required String reason,
    required String correctedById,
    required String correctedByName,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/attendance/correct'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'shiftDate': shiftDate,
          'employeeId': employeeId,
          'employeeName': employeeName,
          'stationId': stationId,
          'originalStatus': originalStatus,
          'newStatus': newStatus,
          if (correctedCheckIn != null && correctedCheckIn.isNotEmpty) 'correctedCheckIn': correctedCheckIn,
          if (correctedCheckOut != null && correctedCheckOut.isNotEmpty) 'correctedCheckOut': correctedCheckOut,
          'reason': reason,
          'correctedById': correctedById,
          'correctedByName': correctedByName,
        }),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        return {'success': true, ...Map<String, dynamic>.from(data)};
      }
      return {'success': false, 'error': data['error'] ?? 'Correction failed'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>?> fetchRouteLogs({
    String? employeeId,
    String? zone,
    String? date,
  }) async {
    try {
      final query = <String, String>{};
      if (employeeId != null && employeeId.isNotEmpty) query['employeeId'] = employeeId;
      if (zone != null && zone.isNotEmpty && zone.toUpperCase() != 'ALL') query['zone'] = zone;
      if (date != null && date.isNotEmpty) query['date'] = date;
      final uri = Uri.parse('$baseUrl/attendance/location-logs').replace(queryParameters: query.isEmpty ? null : query);
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          return Map<String, dynamic>.from(data);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> reportGpsAlert({
    required String employeeId,
    required String employeeName,
    required String stationId,
    required String zone,
    String alertType = 'GPS_OFF',
    String details = 'Location services disabled during active shift.',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/attendance/gps-alert'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'employeeId': employeeId,
          'employeeName': employeeName,
          'stationId': stationId,
          'zone': zone,
          'alertType': alertType,
          'details': details,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static String exportReportUrl(String type) => '$baseUrl/reports/export?type=$type';
}

