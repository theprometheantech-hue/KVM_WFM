class StationDutyLog {
  final String stationId;
  final String stationName;
  final String machineCode;
  final String stateName;
  final String districtName;
  final String zone; // Hub / Area
  final int geofenceRadiusM;
  final double? stationLatitude;
  final double? stationLongitude;
  final String employeeName;
  final String employeeId;
  final bool isPresent;
  final String? checkInTime;
  final double? checkinLatitude;
  final double? checkinLongitude;
  final String? checkinAddress;
  final String? address;
  final int binCapacity;
  final int todayBottlesReceived;
  final int todayBottlesPacked;
  final int todayCratesPacked;
  final int todayBottlesDamaged;
  final int todayBottlesDispatched;
  final int todayCratesDispatched;
  final bool missedCheckout;
  final String? lastCheckinAt;
  final String? lastGpsAt;
  final String lastUpdatedTime;
  final String faultStatus; // 'OPERATIONAL' or 'FAULT'
  final String? faultType;
  final String? faultNotes;

  StationDutyLog({
    required this.stationId,
    required this.stationName,
    required this.machineCode,
    this.stateName = 'Tamil Nadu',
    this.districtName = 'Tiruvannamalai',
    this.zone = 'North',
    this.geofenceRadiusM = 500,
    this.stationLatitude,
    this.stationLongitude,
    required this.employeeName,
    required this.employeeId,
    required this.isPresent,
    this.checkInTime,
    this.checkinLatitude,
    this.checkinLongitude,
    this.checkinAddress,
    this.address,
    this.binCapacity = 500,
    required this.todayBottlesReceived,
    required this.todayBottlesPacked,
    required this.todayCratesPacked,
    this.todayBottlesDamaged = 0,
    this.todayBottlesDispatched = 0,
    this.todayCratesDispatched = 0,
    this.missedCheckout = false,
    this.lastCheckinAt,
    this.lastGpsAt,
    required this.lastUpdatedTime,
    this.faultStatus = 'OPERATIONAL',
    this.faultType,
    this.faultNotes,
  });

  StationDutyLog copyWith({
    String? stationName,
    String? machineCode,
    String? stateName,
    String? districtName,
    String? zone,
    int? geofenceRadiusM,
    double? stationLatitude,
    double? stationLongitude,
    String? employeeName,
    String? employeeId,
    bool? isPresent,
    String? checkInTime,
    double? checkinLatitude,
    double? checkinLongitude,
    String? checkinAddress,
    String? address,
    int? binCapacity,
    int? todayBottlesReceived,
    int? todayBottlesPacked,
    int? todayCratesPacked,
    int? todayBottlesDamaged,
    int? todayBottlesDispatched,
    int? todayCratesDispatched,
    bool? missedCheckout,
    String? lastCheckinAt,
    String? lastGpsAt,
    String? lastUpdatedTime,
    String? faultStatus,
    String? faultType,
    String? faultNotes,
  }) {
    return StationDutyLog(
      stationId: stationId,
      stationName: stationName ?? this.stationName,
      machineCode: machineCode ?? this.machineCode,
      stateName: stateName ?? this.stateName,
      districtName: districtName ?? this.districtName,
      zone: zone ?? this.zone,
      geofenceRadiusM: geofenceRadiusM ?? this.geofenceRadiusM,
      stationLatitude: stationLatitude ?? this.stationLatitude,
      stationLongitude: stationLongitude ?? this.stationLongitude,
      employeeName: employeeName ?? this.employeeName,
      employeeId: employeeId ?? this.employeeId,
      isPresent: isPresent ?? this.isPresent,
      checkInTime: checkInTime ?? this.checkInTime,
      checkinLatitude: checkinLatitude ?? this.checkinLatitude,
      checkinLongitude: checkinLongitude ?? this.checkinLongitude,
      checkinAddress: checkinAddress ?? this.checkinAddress,
      address: address ?? this.address,
      binCapacity: binCapacity ?? this.binCapacity,
      todayBottlesReceived: todayBottlesReceived ?? this.todayBottlesReceived,
      todayBottlesPacked: todayBottlesPacked ?? this.todayBottlesPacked,
      todayCratesPacked: todayCratesPacked ?? this.todayCratesPacked,
      todayBottlesDamaged: todayBottlesDamaged ?? this.todayBottlesDamaged,
      todayBottlesDispatched: todayBottlesDispatched ?? this.todayBottlesDispatched,
      todayCratesDispatched: todayCratesDispatched ?? this.todayCratesDispatched,
      missedCheckout: missedCheckout ?? this.missedCheckout,
      lastCheckinAt: lastCheckinAt ?? this.lastCheckinAt,
      lastGpsAt: lastGpsAt ?? this.lastGpsAt,
      lastUpdatedTime: lastUpdatedTime ?? this.lastUpdatedTime,
      faultStatus: faultStatus ?? this.faultStatus,
      faultType: faultType ?? this.faultType,
      faultNotes: faultNotes ?? this.faultNotes,
    );
  }
}

