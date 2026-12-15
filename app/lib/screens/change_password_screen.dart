import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/tracker_service.dart';
import 'login_screen.dart';

class ChangePasswordScreen extends StatefulWidget {
  final String employeeId;
  final bool isForcedFirstTime;

  const ChangePasswordScreen({
    super.key,
    required this.employeeId,
    this.isForcedFirstTime = false,
  });

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final tracker = TrackerService();
  final _oldPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  bool _isSaving = false;
  bool _obscureOldPass = true;
  bool _obscureNewPass = true;
  bool _obscureConfirmPass = true;

  InputDecoration _passwordDecoration({
    required String label,
    required IconData icon,
    required bool obscured,
    required VoidCallback onToggle,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      suffixIcon: IconButton(
        tooltip: obscured ? 'Show password' : 'Hide password',
        icon: Icon(obscured ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
        onPressed: onToggle,
      ),
    );
  }

  Future<void> _updatePassword() async {
    if (_newPassCtrl.text.isEmpty || _confirmPassCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all password fields.')),
      );
      return;
    }

    if (_newPassCtrl.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password must be at least 6 characters.')),
      );
      return;
    }

    if (_newPassCtrl.text != _confirmPassCtrl.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New password and confirm password do not match.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    await tracker.updatePasswordForEmployee(widget.employeeId, _newPassCtrl.text);
    await tracker.clearLoginSession();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Permanent password saved! Please log in with your new password.'),
          backgroundColor: AppColors.success,
        ),
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SimpleLoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isForcedFirstTime ? 'Create Permanent Password' : 'Change Password'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), shape: BoxShape.circle),
                    child: const Icon(Icons.lock_reset, color: AppColors.primary, size: 40),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.isForcedFirstTime ? 'Security Setup: Set New Password' : 'Password Management',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Per corporate security policy, passwords expire every 3 months (90 days). Please choose a password you will remember.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 24),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!widget.isForcedFirstTime) ...[
                          TextField(
                            controller: _oldPassCtrl,
                            obscureText: _obscureOldPass,
                            decoration: _passwordDecoration(
                              label: 'Current Password',
                              icon: Icons.lock_outline,
                              obscured: _obscureOldPass,
                              onToggle: () => setState(() => _obscureOldPass = !_obscureOldPass),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        TextField(
                          controller: _newPassCtrl,
                          obscureText: _obscureNewPass,
                          decoration: _passwordDecoration(
                            label: 'New Password (Min 6 chars)',
                            icon: Icons.lock,
                            obscured: _obscureNewPass,
                            onToggle: () => setState(() => _obscureNewPass = !_obscureNewPass),
                          ),
                        ),
                        const SizedBox(height: 14),

                        TextField(
                          controller: _confirmPassCtrl,
                          obscureText: _obscureConfirmPass,
                          decoration: _passwordDecoration(
                            label: 'Confirm New Password',
                            icon: Icons.lock,
                            obscured: _obscureConfirmPass,
                            onToggle: () => setState(() => _obscureConfirmPass = !_obscureConfirmPass),
                          ),
                        ),
                        const SizedBox(height: 22),

                        ElevatedButton(
                          onPressed: _isSaving ? null : _updatePassword,
                          child: _isSaving
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Text('Save Password & Return to Login'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

