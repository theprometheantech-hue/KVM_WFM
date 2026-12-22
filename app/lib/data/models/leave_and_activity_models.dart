class LeaveRequestRecord {
  final String leaveId;
  final String employeeId;
  final String employeeName;
  final String role;
  final String zone;
  final String stationId;
  final String stationName;
  final String leaveType;
  final String startDate;
  final String endDate;
  final int totalDays;
  final String reason;
  final String status; // PENDING | APPROVED | REJECTED
  final String? reviewedById;
  final String? reviewedByName;
  final String? reviewNote;
  final String createdAt;

  LeaveRequestRecord({
    required this.leaveId,
    required this.employeeId,
    required this.employeeName,
    this.role = 'Employee',
    this.zone = 'Unassigned',
    this.stationId = '',
    this.stationName = '',
    this.leaveType = 'Casual Leave',
    required this.startDate,
    required this.endDate,
    this.totalDays = 1,
    this.reason = '',
    this.status = 'PENDING',
    this.reviewedById,
    this.reviewedByName,
    this.reviewNote,
    this.createdAt = '',
  });

  factory LeaveRequestRecord.fromJson(Map<String, dynamic> json) {
    return LeaveRequestRecord(
      leaveId: (json['leaveId'] ?? '').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
      employeeName: (json['employeeName'] ?? '').toString(),
      role: (json['role'] ?? 'Employee').toString(),
      zone: (json['zone'] ?? 'Unassigned').toString(),
      stationId: (json['stationId'] ?? '').toString(),
      stationName: (json['stationName'] ?? '').toString(),
      leaveType: (json['leaveType'] ?? 'Casual Leave').toString(),
      startDate: (json['startDate'] ?? '').toString(),
      endDate: (json['endDate'] ?? '').toString(),
      totalDays: int.tryParse((json['totalDays'] ?? 1).toString()) ?? 1,
      reason: (json['reason'] ?? '').toString(),
      status: (json['status'] ?? 'PENDING').toString().toUpperCase(),
      reviewedById: json['reviewedById']?.toString(),
      reviewedByName: json['reviewedByName']?.toString(),
      reviewNote: json['reviewNote']?.toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}

class CustomerFeedbackRecord {
  final String feedbackId;
  final String stationId;
  final String stationName;
  final String machineCode;
  final String zone;
  final String employeeId;
  final String employeeName;
  final String feedbackType; // COMPLAINT | FEEDBACK
  final String category;
  final String severity; // LOW | MEDIUM | HIGH
  final String customerName;
  final String customerMobile;
  final String notes;
  final String status; // OPEN | RESOLVED
  final String? resolvedBy;
  final String? resolutionNote;
  final String createdAt;

  CustomerFeedbackRecord({
    required this.feedbackId,
    required this.stationId,
    required this.stationName,
    this.machineCode = '',
    this.zone = 'Unassigned',
    required this.employeeId,
    required this.employeeName,
    this.feedbackType = 'COMPLAINT',
    this.category = 'Other',
    this.severity = 'MEDIUM',
    this.customerName = '',
    this.customerMobile = '',
    required this.notes,
    this.status = 'OPEN',
    this.resolvedBy,
    this.resolutionNote,
    this.createdAt = '',
  });

  factory CustomerFeedbackRecord.fromJson(Map<String, dynamic> json) {
    return CustomerFeedbackRecord(
      feedbackId: (json['feedbackId'] ?? '').toString(),
      stationId: (json['stationId'] ?? '').toString(),
      stationName: (json['stationName'] ?? '').toString(),
      machineCode: (json['machineCode'] ?? '').toString(),
      zone: (json['zone'] ?? 'Unassigned').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
      employeeName: (json['employeeName'] ?? '').toString(),
      feedbackType: (json['feedbackType'] ?? 'COMPLAINT').toString().toUpperCase(),
      category: (json['category'] ?? 'Other').toString(),
      severity: (json['severity'] ?? 'MEDIUM').toString().toUpperCase(),
      customerName: (json['customerName'] ?? '').toString(),
      customerMobile: (json['customerMobile'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      status: (json['status'] ?? 'OPEN').toString().toUpperCase(),
      resolvedBy: json['resolvedBy']?.toString(),
      resolutionNote: json['resolutionNote']?.toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}

class ActivityNotificationRecord {
  final String notifId;
  final String actorId;
  final String actorName;
  final String actorRole;
  final String zone;
  final String stationId;
  final String stationName;
  final String category;
  final String title;
  final String message;
  final String severity; // INFO | WARN | ALERT
  final double? latitude;
  final double? longitude;
  final String createdAt;

  ActivityNotificationRecord({
    required this.notifId,
    required this.actorId,
    required this.actorName,
    this.actorRole = 'Employee',
    this.zone = 'Unassigned',
    this.stationId = '',
    this.stationName = '',
    this.category = 'SHIFT',
    required this.title,
    required this.message,
    this.severity = 'INFO',
    this.latitude,
    this.longitude,
    this.createdAt = '',
  });

  factory ActivityNotificationRecord.fromJson(Map<String, dynamic> json) {
    return ActivityNotificationRecord(
      notifId: (json['notifId'] ?? '').toString(),
      actorId: (json['actorId'] ?? '').toString(),
      actorName: (json['actorName'] ?? '').toString(),
      actorRole: (json['actorRole'] ?? 'Employee').toString(),
      zone: (json['zone'] ?? 'Unassigned').toString(),
      stationId: (json['stationId'] ?? '').toString(),
      stationName: (json['stationName'] ?? '').toString(),
      category: (json['category'] ?? 'SHIFT').toString().toUpperCase(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      severity: (json['severity'] ?? 'INFO').toString().toUpperCase(),
      latitude: json['latitude'] != null ? double.tryParse(json['latitude'].toString()) : null,
      longitude: json['longitude'] != null ? double.tryParse(json['longitude'].toString()) : null,
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}

class HubRecord {
  final String hubId;
  final String hubName;
  final String description;
  final int stationCount;
  final int supervisorCount;

  HubRecord({
    required this.hubId,
    required this.hubName,
    this.description = '',
    this.stationCount = 0,
    this.supervisorCount = 0,
  });

  factory HubRecord.fromJson(Map<String, dynamic> json) {
    return HubRecord(
      hubId: (json['hubId'] ?? '').toString(),
      hubName: (json['hubName'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      stationCount: int.tryParse((json['stationCount'] ?? 0).toString()) ?? 0,
      supervisorCount: int.tryParse((json['supervisorCount'] ?? 0).toString()) ?? 0,
    );
  }
}
