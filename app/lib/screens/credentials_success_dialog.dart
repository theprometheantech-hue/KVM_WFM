import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/onboarding_model.dart';

/// Full-screen responsive credentials confirmation dialog shared by Fleet Monitor & Staff Management.
class CredentialsSuccessDialog extends StatelessWidget {
  final RegisteredEmployee emp;

  const CredentialsSuccessDialog({super.key, required this.emp});

  static Future<void> show(BuildContext context, RegisteredEmployee emp) {
    return showDialog(
      context: context,
      useSafeArea: false,
      builder: (_) => CredentialsSuccessDialog(emp: emp),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final isWide = screenW >= 650;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.green.shade200),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.green.shade100,
                child: const Icon(Icons.check_circle, color: Colors.green, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Employee Created & Assigned!',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: context.primaryText),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      emp.fullName,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: context.brandAccent),
                    ),
                    Text(
                      'Station: ${emp.assignedStationName ?? 'Unassigned'}',
                      style: TextStyle(fontSize: 12.5, color: context.secondaryText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Login Credentials',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: context.primaryText),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.softTint(AppColors.info, lightAlpha: 0.08, darkAlpha: 0.16),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.brandAccent.withOpacity(0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _credRow('Employee ID / Username', emp.employeeId),
              const Divider(height: 18),
              _credRow('Mobile Login', emp.mobileNumber),
              const Divider(height: 18),
              _credRow('Temporary Password', emp.password),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: context.cardBg,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy All Credentials', style: TextStyle(fontWeight: FontWeight.w600)),
                  onPressed: () async {
                    final txt = 'Employee ID: ${emp.employeeId}\nMobile: ${emp.mobileNumber}\nPassword: ${emp.password}\nStation: ${emp.assignedStationName ?? 'Unassigned'}';
                    await Clipboard.setData(ClipboardData(text: txt));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Credentials copied to clipboard!'), backgroundColor: Colors.green),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Send Credentials Directly to Employee:',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 46,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.green.shade700,
                    side: BorderSide(color: Colors.green.shade400),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.chat, size: 18),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('WhatsApp', maxLines: 1, style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  onPressed: () async {
                    final msg = Uri.encodeComponent(
                      'Welcome to KVM WFM, ${emp.fullName}!\nEmployee ID: ${emp.employeeId}\nMobile Login: ${emp.mobileNumber}\nTemp Password: ${emp.password}\nStation: ${emp.assignedStationName ?? 'Unassigned'}',
                    );
                    final phone = emp.mobileNumber.replaceAll(RegExp(r'[^0-9]'), '');
                    final url = Uri.parse('https://wa.me/${phone.length == 10 ? '91$phone' : phone}?text=$msg');
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  },
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 46,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue.shade700,
                    side: BorderSide(color: Colors.blue.shade400),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.sms_outlined, size: 18),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('SMS', maxLines: 1, style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  onPressed: () async {
                    final msg = Uri.encodeComponent(
                      'KVM WFM Login - ID: ${emp.employeeId} / Mobile: ${emp.mobileNumber}, Pass: ${emp.password}, Station: ${emp.assignedStationName ?? 'Unassigned'}',
                    );
                    final url = Uri.parse('sms:${emp.mobileNumber}?body=$msg');
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Done', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );

    if (isWide) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: body,
          ),
        ),
      );
    }

    return Dialog.fullscreen(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Credentials Ready', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: body,
        ),
      ),
    );
  }

  Widget _credRow(String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: SelectableText(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.blueAccent),
          ),
        ),
      ],
    );
  }
}
