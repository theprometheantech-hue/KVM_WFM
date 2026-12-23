import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/localization/language_service.dart';
import '../../core/utils/app_helpers.dart';
import '../../data/services/tracker_service.dart';

class CashReconciliationScreen extends StatefulWidget {
  const CashReconciliationScreen({super.key});

  @override
  State<CashReconciliationScreen> createState() => _CashReconciliationScreenState();
}

class _CashReconciliationScreenState extends State<CashReconciliationScreen> {
  final tracker = TrackerService();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: tracker,
      builder: (context, _) {
        final stns = tracker.visibleStations;
        final totalCashGiven = tracker.cashExchanges.fold<double>(0, (sum, e) => sum + e.cashPaidToCustomer);
        final totalManualBottles = tracker.cashExchanges.fold<int>(0, (sum, e) => sum + e.bottlesCollected);
        final totalMachineBottles = stns.fold<int>(0, (sum, s) => sum + s.todayBottlesReceived);
        final totalDamaged = stns.fold<int>(0, (sum, s) => sum + s.todayBottlesDamaged);
        final totalDispatched = stns.fold<int>(0, (sum, s) => sum + s.todayBottlesDispatched);

        final reimbursedCount = tracker.cashExchanges.where((e) => e.isDigitallyReimbursed).length;
        final pendingCount = tracker.cashExchanges.where((e) => !e.isDigitallyReimbursed).length;
        final pendingAmount = tracker.cashExchanges
            .where((e) => !e.isDigitallyReimbursed)
            .fold<double>(0, (sum, e) => sum + e.cashPaidToCustomer);

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                tr('cash_audit_title'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              bottom: TabBar(
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: Colors.amberAccent,
                indicatorWeight: 3,
                tabs: [
                  Tab(icon: const Icon(Icons.precision_manufacturing, size: 18), text: tr('machine_ledger')),
                  Tab(icon: const Icon(Icons.payments_outlined, size: 18), text: tr('cash_ledger')),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                // =========================================================
                // TAB 1: MACHINE BOTTLE LEDGER (Vending Machine + Manual)
                // =========================================================
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      color: context.softTint(AppColors.info, lightAlpha: 0.08, darkAlpha: 0.16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _statTile(
                                  'Vending Machine Total',
                                  '$totalMachineBottles btls',
                                  Icons.recycling,
                                  context.brandAccent,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _statTile(
                                  'Incl. Manual Cash',
                                  '$totalManualBottles btls',
                                  Icons.payments_outlined,
                                  Colors.green.shade800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _badge(Icons.arrow_circle_down, 'Direct Machine: ${(totalMachineBottles - totalManualBottles).clamp(0, 999999)} btls', Colors.indigo),
                              _badge(Icons.local_shipping_outlined, 'Dispatched: $totalDispatched btls', Colors.deepPurple),
                              _badge(Icons.broken_image_outlined, 'Damaged: $totalDamaged btls', Colors.brown),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: stns.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final s = stns[idx];
                          final manualForStation = tracker.cashExchanges
                              .where((e) => e.stationId == s.stationId)
                              .fold<int>(0, (sum, e) => sum + e.bottlesCollected);
                          final directMachine = (s.todayBottlesReceived - manualForStation).clamp(0, 999999);

                          return Card(
                            elevation: 1.5,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${s.stationName} (${s.zone})',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        '${s.todayBottlesReceived} Total btls',
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 14),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Machine: ${s.machineCode} • Operator: ${s.employeeName}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                  const Divider(height: 14),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _badge(Icons.qr_code_2, 'Direct: $directMachine', Colors.blue.shade800),
                                      _badge(Icons.payments_outlined, 'Manual Cash: $manualForStation', Colors.green.shade800),
                                      _badge(Icons.inventory_2_outlined, 'Packed: ${s.todayBottlesPacked}', Colors.orange.shade800),
                                      _badge(Icons.local_shipping_outlined, 'Dispatched: ${s.todayBottlesDispatched}', Colors.deepPurple),
                                      if (s.todayBottlesDamaged > 0)
                                        _badge(Icons.broken_image_outlined, 'Damaged: ${s.todayBottlesDamaged}', Colors.brown),
                                    ],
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

                // =========================================================
                // TAB 2: MANUAL CASH PAYOUT LEDGER
                // =========================================================
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      color: context.softTint(AppColors.info, lightAlpha: 0.08, darkAlpha: 0.16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _statTile(
                                  'Total Cash Paid Out',
                                  '₹${totalCashGiven.toStringAsFixed(0)}',
                                  Icons.payments_outlined,
                                  context.brandAccent,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _statTile(
                                  'Manual Cash Bottles',
                                  '$totalManualBottles btls',
                                  Icons.recycling,
                                  context.isDark ? AppColors.darkSuccess : Colors.green.shade800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _pillStatus(
                                Icons.check_circle,
                                '$reimbursedCount Settled (UPI Received)',
                                context.softTint(AppColors.success, lightAlpha: 0.14, darkAlpha: 0.22),
                                context.isDark ? AppColors.darkSuccess : Colors.green.shade900,
                              ),
                              _pillStatus(
                                Icons.hourglass_bottom,
                                '$pendingCount Pending (₹${pendingAmount.toStringAsFixed(0)} Owed to Staff)',
                                context.softTint(AppColors.warning, lightAlpha: 0.14, darkAlpha: 0.22),
                                context.isDark ? AppColors.darkWarning : Colors.amber.shade900,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: tracker.cashExchanges.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'No manual cash transactions logged yet.\nWhen employees hand over cash and feed bottles into the machine, they will appear here.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey, height: 1.5),
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: tracker.cashExchanges.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (context, idx) {
                                final item = tracker.cashExchanges[idx];
                                return Card(
                                  elevation: 1.5,
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.stationName,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '₹${item.cashPaidToCustomer.toStringAsFixed(0)} Paid',
                                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade800, fontSize: 16),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Machine: ${item.machineCode} • Worker: ${item.employeeName} (${item.employeeId})',
                                          style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                                        ),
                                        const Divider(height: 16),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            _badge(
                                              Icons.check,
                                              '${item.bottlesCollected} Bottles Fed to Machine',
                                              Colors.teal,
                                            ),
                                            _badge(
                                              item.isDigitallyReimbursed ? Icons.qr_code : Icons.warning_amber,
                                              item.isDigitallyReimbursed ? tr('settled_reimbursed') : tr('pending_owed'),
                                              item.isDigitallyReimbursed ? Colors.green : Colors.amber.shade900,
                                            ),
                                          ],
                                        ),
                                        if (item.note != null && item.note!.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text('Note: ${item.note}', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                                        ],
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'Time: ${formatIstTimestamp(item.timestamp)}',
                                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (!item.isDigitallyReimbursed && !tracker.isSupervisorRestricted)
                                              TextButton.icon(
                                                style: TextButton.styleFrom(
                                                  foregroundColor: Colors.green.shade800,
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                  minimumSize: Size.zero,
                                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                ),
                                                icon: const Icon(Icons.check_circle_outline, size: 15),
                                                label: Text(tr('mark_settled'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                                onPressed: () async {
                                                  await tracker.settleCashExchange(item.id);
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      const SnackBar(
                                                        content: Text('Cash payout marked as Settled.'),
                                                        backgroundColor: Colors.green,
                                                      ),
                                                    );
                                                  }
                                                },
                                              ),
                                          ],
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
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _pillStatus(IconData icon, String text, Color bgColor, Color fgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fgColor, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: fgColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.12),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: color)),
                Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
