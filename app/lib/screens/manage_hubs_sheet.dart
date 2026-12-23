import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/localization/language_service.dart';
import '../data/models/leave_and_activity_models.dart';
import '../data/services/tracker_service.dart';

Future<void> showManageHubsSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _ManageHubsModal(),
  );
}

class _ManageHubsModal extends StatefulWidget {
  const _ManageHubsModal();

  @override
  State<_ManageHubsModal> createState() => _ManageHubsModalState();
}

class _ManageHubsModalState extends State<_ManageHubsModal> {
  final tracker = TrackerService();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await tracker.refreshHubs();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _showHubEditor({HubRecord? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.hubName ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String? errMsg;
    bool saving = false;

    await showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (_, setDState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(existing == null ? 'Add New Hub / Area' : 'Rename Hub / Area'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (existing != null) ...[
                Text(
                  'Renaming "${existing.hubName}" updates all linked Stations & Supervisors automatically.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Hub / Area Name *',
                  hintText: 'e.g. Vellore Hub, Arani Hub, Polur East',
                  prefixIcon: Icon(Icons.hub_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Description (Optional)',
                  hintText: 'e.g. Covers Vellore & Katpadi stations',
                ),
              ),
              if (errMsg != null) ...[
                const SizedBox(height: 10),
                Text(errMsg!, style: TextStyle(color: Colors.red.shade800, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dCtx), child: Text(tr('cancel'))),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty || !RegExp(r'[a-zA-Z\u0B80-\u0BFF]').hasMatch(name)) {
                        setDState(() => errMsg = 'Hub name must include letters.');
                        return;
                      }
                      setDState(() {
                        saving = true;
                        errMsg = null;
                      });
                      final res = existing == null
                          ? await tracker.createHub(name, description: descCtrl.text.trim())
                          : await tracker.renameHub(
                              hubId: existing.hubId,
                              oldName: existing.hubName,
                              newName: name,
                              description: descCtrl.text.trim(),
                            );
                      if (!mounted) return;
                      if (res['success'] == true) {
                        Navigator.pop(dCtx);
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(existing == null ? 'Hub "$name" created!' : 'Hub renamed to "$name"!'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      } else {
                        setDState(() {
                          saving = false;
                          errMsg = res['error']?.toString() ?? 'Operation failed';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : (existing == null ? 'Create Hub' : 'Save Name')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteHub(HubRecord hub) async {
    final otherHubs = tracker.hubNames.where((n) => n.toLowerCase() != hub.hubName.toLowerCase()).toList();
    String reassignTo = otherHubs.isNotEmpty ? otherHubs.first : 'Unassigned';

    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (_, setDState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Delete "${hub.hubName}"?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${hub.stationCount} station(s) and ${hub.supervisorCount} supervisor(s) belong to this Hub.',
                style: const TextStyle(fontSize: 13),
              ),
              if (hub.stationCount > 0 || hub.supervisorCount > 0) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: reassignTo,
                  decoration: const InputDecoration(labelText: 'Reassign Existing Staff & Stations To:'),
                  items: [
                    ...otherHubs.map((h) => DropdownMenuItem(value: h, child: Text(h))),
                    const DropdownMenuItem(value: 'Unassigned', child: Text('Unassigned')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDState(() => reassignTo = v);
                  },
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx, false), child: Text(tr('cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(dCtx, true),
              child: const Text('Delete Hub'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final res = await tracker.deleteHub(
      hubId: hub.hubId,
      hubName: hub.hubName,
      reassignToHub: reassignTo,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hub "${hub.hubName}" removed.'), backgroundColor: Colors.orange.shade800),
      );
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['error']?.toString() ?? 'Delete blocked'), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hubs = tracker.hubs;
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.hub_rounded, color: Colors.indigo.shade700),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('manage_hubs'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                        const Text('Add, rename or remove operational Hubs for Supervisors & Stations', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text('Add New Hub / Zonal Area', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () => _showHubEditor(),
                ),
              ),
            ),
            const Divider(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : hubs.isEmpty
                      ? const Center(child: Text('No Hubs configured yet.', style: TextStyle(color: AppColors.textSecondary)))
                      : ListView.separated(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: hubs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final h = hubs[i];
                            return Card(
                              elevation: 1,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Colors.indigo.shade50,
                                  child: Icon(Icons.location_city_rounded, color: Colors.indigo.shade700, size: 20),
                                ),
                                title: Text(h.hubName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                subtitle: Text(
                                  '${h.stationCount} Station(s) • ${h.supervisorCount} Supervisor(s)'
                                  '${h.description.isNotEmpty ? '\n${h.description}' : ''}',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary),
                                      tooltip: 'Rename Hub',
                                      onPressed: () => _showHubEditor(existing: h),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                                      tooltip: 'Delete Hub',
                                      onPressed: () => _confirmDeleteHub(h),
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
      ),
    );
  }
}
