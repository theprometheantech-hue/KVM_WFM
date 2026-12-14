import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/onboarding_model.dart';

class TruckGatePassDialog extends StatelessWidget {
  final TruckLoadingRecord record;

  const TruckGatePassDialog({super.key, required this.record});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with Company Stamp
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'VENDOR GATE PASS',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pass ID: ${record.loadingId}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.green),
                    ),
                    child: const Text('AUTHORIZED', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 10)),
                  ),
                ],
              ),
            const Divider(height: 24),

            // Logistics Details Grid
            _receiptRow('Origin Station', '${record.stationId} (${record.machineCode})'),
            _receiptRow('Recycling / Vendor', record.vendorName),
            _receiptRow('Packages Loaded', '${record.packagesCount} Crates / Bags'),
            _receiptRow('Total Bottle Count', '${record.totalBottlesLoaded} Bottles'),
            _receiptRow('Truck Vehicle No.', record.truckVehicleNumber),
            _receiptRow('Driver Name', record.driverName),
            _receiptRow('Driver Mobile', record.driverMobile.isEmpty ? 'N/A' : record.driverMobile),
            _receiptRow('Dispatch Timestamp', record.timestamp),
            _receiptRow('Cleared By Worker', '${record.employeeName} (${record.employeeId})'),

            const Divider(height: 24),

            // Driver Acknowledgement Note
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(8)),
              child: const Row(
                children: [
                  Icon(Icons.verified_user, color: Colors.teal, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Driver custody confirmed. Scanned and verified for gate exit and transport to vendor hub.',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.share, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Share PDF Pass', maxLines: 1),
                    ),
                    onPressed: () async {
                      final passText = '''VENDOR GATE PASS (${record.loadingId}) - AUTHORIZED
Origin: ${record.stationId} (${record.machineCode})
Vendor: ${record.vendorName}
Packages: ${record.packagesCount} Crates / Bags
Total Bottles: ${record.totalBottlesLoaded} Bottles
Truck No: ${record.truckVehicleNumber}
Driver: ${record.driverName} (${record.driverMobile.isEmpty ? 'N/A' : record.driverMobile})
Time: ${record.timestamp}
Worker: ${record.employeeName} (${record.employeeId})''';
                      await Clipboard.setData(ClipboardData(text: passText));
                      final waUrl = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(passText)}');
                      await launchUrl(waUrl, mode: LaunchMode.externalApplication);
                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Gate Pass copied & opened for sharing!')),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _receiptRow(String title, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              val,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

