// HTTP API Service for Cloud Sync (Works with Hostinger VPS, Railway, Render, or Localhost)
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/duty_log_model.dart';
import '../models/duty_feed_entry.dart';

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
          'timestamp': DateTime.now().toIso8601String(),
        }),
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      // Graceful offline fallback
      return false;
    }
  }

  // 2. Post Inflow: Customer Bottles Received to Cloud DB
  static Future<bool> postBottlesReceived({
    required String stationId,
    required String employeeId,
    required int bottleCount,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/readings'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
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
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/readings'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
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
            zone: (json['zone'] ?? 'North').toString(),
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
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/fleet/readings'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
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
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchLoginLogs() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/attendance/login-logs')).timeout(const Duration(seconds: 10));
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
}

