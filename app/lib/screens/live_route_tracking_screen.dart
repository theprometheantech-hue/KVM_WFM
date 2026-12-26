import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_colors.dart';
import '../data/services/api_service.dart';
import '../data/services/tracker_service.dart';

class LiveRouteTrackingScreen extends StatefulWidget {
  const LiveRouteTrackingScreen({super.key});

  @override
  State<LiveRouteTrackingScreen> createState() => _LiveRouteTrackingScreenState();
}

class _LiveRouteTrackingScreenState extends State<LiveRouteTrackingScreen> {
  final tracker = TrackerService();
  bool _loading = true;
  List<Map<String, dynamic>> _logs = [];
  Map<String, dynamic> _distanceByEmp = {};
  late String _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _loadRoutes();
  }

  Future<void> _loadRoutes() async {
    setState(() => _loading = true);
    final zone = tracker.isSupervisorRestricted ? tracker.currentHrmsZone : null;
    final res = await ApiService.fetchRouteLogs(zone: zone, date: _selectedDate);
    if (!mounted) return;
    setState(() {
      _logs = List<Map<String, dynamic>>.from(res?['logs'] ?? []);
      _distanceByEmp = Map<String, dynamic>.from(res?['distanceKmByEmployee'] ?? {});
      _loading = false;
    });
  }

  Future<void> _openMap(double lat, double lon) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lon');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _downloadCsv(String type) async {
    final uri = Uri.parse(ApiService.exportReportUrl(type));
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final activeStations = tracker.visibleStations.where((s) => s.isPresent).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Route & Exports'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.download_rounded),
            tooltip: 'Export Reports (CSV)',
            onSelected: _downloadCsv,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'fleet', child: Text('Export Fleet CSV')),
              PopupMenuItem(value: 'duty', child: Text('Export Duty Logs CSV')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadRoutes,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadRoutes,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Text('Active Field Staff', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('Date: $_selectedDate', style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
              ],
            ),
            const SizedBox(height: 8),
            if (activeStations.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No operators currently checked in.', style: TextStyle(color: Colors.blueGrey)),
                ),
              )
            else
              ...activeStations.map((s) {
                final distKm = _distanceByEmp[s.employeeId] ?? 0;
                final hasCoords = s.checkinLatitude != null && s.checkinLongitude != null;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.teal,
                      child: Icon(Icons.person_pin_circle_rounded, color: Colors.white),
                    ),
                    title: Text('${s.employeeName} (${s.employeeId})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                    subtitle: Text(
                      '${s.stationName} • ${s.zone} Hub\nDistance today: $distKm km${s.lastGpsAt != null ? ' • Last GPS: ${s.lastGpsAt}' : ''}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: hasCoords
                        ? IconButton(
                            icon: const Icon(Icons.map_rounded, color: AppColors.primary),
                            tooltip: 'Open in Maps',
                            onPressed: () => _openMap(s.checkinLatitude!, s.checkinLongitude!),
                          )
                        : null,
                  ),
                );
              }),
            const SizedBox(height: 16),
            const Text('Daily GPS Route Trail', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            else if (_logs.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No GPS pings recorded for this date.', style: TextStyle(color: Colors.blueGrey)),
                ),
              )
            else
              ..._logs.map((l) {
                final lat = (l['latitude'] as num?)?.toDouble();
                final lon = (l['longitude'] as num?)?.toDouble();
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      l['eventType'] == 'CHECKIN'
                          ? Icons.login_rounded
                          : (l['eventType'] == 'CHECKOUT' ? Icons.logout_rounded : Icons.my_location_rounded),
                      size: 18,
                      color: AppColors.primary,
                    ),
                    title: Text('${l['employeeName']} • ${l['eventType']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                    subtitle: Text('${l['loggedTime']} (${lat?.toStringAsFixed(4)}, ${lon?.toStringAsFixed(4)})', style: const TextStyle(fontSize: 11)),
                    trailing: (lat != null && lon != null)
                        ? IconButton(
                            icon: const Icon(Icons.open_in_new_rounded, size: 17),
                            onPressed: () => _openMap(lat, lon),
                          )
                        : null,
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
