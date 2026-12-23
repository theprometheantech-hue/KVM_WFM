import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/theme_service.dart';
import '../core/localization/language_service.dart';
import '../core/widgets/cinematic_ui.dart';
import '../data/services/tracker_service.dart';
import '../data/services/api_service.dart';
import 'employee_duty_screen.dart';
import 'supervisor_monitor_screen.dart';
import 'change_password_screen.dart';
import 'forgot_password_screen.dart';

class SimpleLoginScreen extends StatefulWidget {
  final bool isAdminPortal;
  final bool autoRedirectSavedAdmin;

  const SimpleLoginScreen({
    super.key,
    this.isAdminPortal = false,
    this.autoRedirectSavedAdmin = true,
  });

  @override
  State<SimpleLoginScreen> createState() => _SimpleLoginScreenState();
}

/// Separate dedicated login screen for System Administrators.
class AdminLoginScreen extends StatelessWidget {
  const AdminLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SimpleLoginScreen(
      isAdminPortal: true,
      autoRedirectSavedAdmin: false,
    );
  }
}

class _SimpleLoginScreenState extends State<SimpleLoginScreen> {
  final tracker = TrackerService();
  bool _rememberMe = false;
  bool _obscurePassword = true;

  final _loginIdCtrl = TextEditingController(text: '');
  final _passwordCtrl = TextEditingController(text: '');

  @override
  void initState() {
    super.initState();
    LanguageService().addListener(_onLangChange);
    tracker.loadSavedCredentials();
    _loadRememberedCredentials();
  }

  Future<void> _loadRememberedCredentials() async {
    final creds = await tracker.getRememberedCredentials();
    if (!mounted) return;

    final remember = creds['rememberMe'] == true;
    final savedRoleIsAdmin = creds['loginRole']?.toString() == 'admin';

    // If Remember Me was saved under the Admin portal and we opened default landing,
    // navigate straight to the separate AdminLoginScreen.
    if (remember &&
        savedRoleIsAdmin &&
        !widget.isAdminPortal &&
        widget.autoRedirectSavedAdmin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.push(
          context,
          FadeSlidePageRoute(builder: (_) => const AdminLoginScreen()),
        );
      });
      return;
    }

    setState(() {
      if (remember && savedRoleIsAdmin == widget.isAdminPortal) {
        _rememberMe = true;
        _loginIdCtrl.text = creds['loginId']?.toString() ?? '';
        _passwordCtrl.text = creds['password']?.toString() ?? '';
      } else {
        _rememberMe = false;
        _loginIdCtrl.clear();
        _passwordCtrl.clear();
      }
    });
  }

  void _openAdminLogin() {
    Navigator.push(
      context,
      FadeSlidePageRoute(builder: (_) => const AdminLoginScreen()),
    );
  }

  void _openEmployeeLogin() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
      return;
    }

    Navigator.pushReplacement(
      context,
      FadeSlidePageRoute(
        builder: (_) => const SimpleLoginScreen(autoRedirectSavedAdmin: false),
      ),
    );
  }

  @override
  void dispose() {
    LanguageService().removeListener(_onLangChange);
    super.dispose();
  }

  void _onLangChange() {
    if (mounted) setState(() {});
  }

  void _handleLogin() async {
    final id = _loginIdCtrl.text.trim();
    final pass = _passwordCtrl.text;

    if (id.isEmpty || pass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isAdminPortal
                ? 'Please enter Admin ID/Email and Password.'
                : 'Please enter Employee / Supervisor ID, Mobile, or Email and Password.',
          ),
        ),
      );
      return;
    }

    if (widget.isAdminPortal) {
      // Dedicated Administrator Authentication
      final adminUser = tracker.findEmployeeByLogin(id, pass);
      final isMasterAdmin = (id.toLowerCase() == 'admin@kvm.com' ||
              id.toLowerCase() == 'admin-01' ||
              id.toLowerCase() == 'admin') &&
          pass == 'Password123';
      final isAdminUser =
          adminUser != null && adminUser.employeeId == 'ADMIN-01';

      if (isMasterAdmin || isAdminUser) {
        if (_rememberMe) {
          await tracker.saveLoginSession(
            role: 'supervisor',
            hrmsRole: 'admin',
            hrmsZone: 'ALL',
            userId: 'ADMIN-01',
            userName: 'System Administrator',
            rememberId: true,
            loginIdentifier: id,
            password: pass,
            loginTab: 'admin',
          );
        } else {
          await tracker.setRememberMeEnabled(false);
          tracker.currentRole = 'supervisor';
          tracker.activeEmployeeName = 'System Administrator';
          tracker.activeEmployeeId = 'ADMIN-01';
        }

        tracker.currentHrmsRole = 'admin';
        tracker.currentHrmsZone = 'ALL';
        ApiService.postLoginTrack(
          employeeId: 'ADMIN-01',
          fullName: 'System Administrator',
          role: 'admin',
          zone: 'ALL',
        );

        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const SupervisorMonitorScreen()),
          (_) => false,
        );
      } else if (adminUser != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
                'Employees & Supervisors sign in via Employee Login.'),
            backgroundColor: Colors.amber.shade800,
            action: SnackBarAction(
              label: 'Employee Login',
              textColor: Colors.white,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid Admin credentials. Access denied.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } else {
      // Employee, Supervisor & Manager Authentication
      final emp = tracker.findEmployeeByLogin(id, pass);
      if (emp != null) {
        if (emp.employeeId == 'ADMIN-01') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                  'This is an Admin account. Please use Admin Login.'),
              backgroundColor: Colors.amber.shade800,
              action: SnackBarAction(
                label: 'Open Admin Login',
                textColor: Colors.white,
                onPressed: _openAdminLogin,
              ),
            ),
          );
          return;
        }

        // Check 1: Mandatory first-time password change
        if (emp.isTemporaryPassword) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => ChangePasswordScreen(
                  employeeId: emp.employeeId, isForcedFirstTime: true),
            ),
          );
          return;
        }

        // Check 2: 90-day password expiry rule
        if (emp.isPasswordExpired) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Password Expired (90-Day Policy)'),
              content: const Text(
                  'Your corporate password has expired (3-month policy). Please set a new password to proceed.'),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChangePasswordScreen(
                            employeeId: emp.employeeId,
                            isForcedFirstTime: false),
                      ),
                    );
                  },
                  child: const Text('Change Password Now'),
                ),
              ],
            ),
          );
          return;
        }

        final isMgr = emp.employeeId.toUpperCase().startsWith('MGR-') ||
            emp.role == 'manager';
        final isSup = emp.employeeId.toUpperCase().startsWith('SUP-') ||
            emp.role == 'supervisor';

        // Match station ONLY for Field Operators (Supervisors & Managers are Hub-based, never fixed to a station)
        String targetStationId = 'STN-001';
        if (!isMgr && !isSup) {
          if (emp.assignedStationId != null &&
              emp.assignedStationId!.isNotEmpty) {
            final idMatch = tracker.stations
                .where((s) => s.stationId == emp.assignedStationId);
            if (idMatch.isNotEmpty) {
              targetStationId = idMatch.first.stationId;
            } else if (emp.assignedStationName != null &&
                emp.assignedStationName!.isNotEmpty) {
              final nameMatch = tracker.stations.where(
                (s) =>
                    s.stationName
                        .toLowerCase()
                        .contains(emp.assignedStationName!.toLowerCase()) ||
                    emp.assignedStationName!
                        .toLowerCase()
                        .contains(s.stationName.toLowerCase()),
              );
              if (nameMatch.isNotEmpty) {
                targetStationId = nameMatch.first.stationId;
              }
            }
          } else if (emp.assignedStationName != null &&
              emp.assignedStationName!.isNotEmpty) {
            final matchedStn = tracker.stations.firstWhere(
              (s) =>
                  s.stationName
                      .toLowerCase()
                      .contains(emp.assignedStationName!.toLowerCase()) ||
                  emp.assignedStationName!
                      .toLowerCase()
                      .contains(s.stationName.toLowerCase()),
              orElse: () => tracker.stations.first,
            );
            targetStationId = matchedStn.stationId;
          } else if (tracker.stations.isNotEmpty) {
            targetStationId = tracker.stations.first.stationId;
          }
        }

        final resolvedHrmsRole =
            isMgr ? 'manager' : (isSup ? 'supervisor' : 'employee');
        final resolvedHrmsZone = isMgr ? 'ALL' : emp.assignedZone;

        if (_rememberMe) {
          await tracker.saveLoginSession(
            role: (isMgr || isSup) ? 'supervisor' : 'employee',
            hrmsRole: resolvedHrmsRole,
            hrmsZone: resolvedHrmsZone,
            userId: emp.employeeId,
            userName: emp.fullName,
            stationId: (!isMgr && !isSup) ? targetStationId : null,
            rememberId: true,
            loginIdentifier: id,
            password: pass,
            loginTab: (isMgr || isSup) ? 'admin' : 'employee',
          );
        } else {
          await tracker.setRememberMeEnabled(false);
          tracker.currentRole = (isMgr || isSup) ? 'supervisor' : 'employee';
          tracker.activeEmployeeName = emp.fullName;
          tracker.activeEmployeeId = emp.employeeId;
          if (!isMgr && !isSup) {
            tracker.activeStationId = targetStationId;
          }
        }

        if (!isMgr && !isSup) {
          tracker.assignEmployeeToStation(
            empId: emp.employeeId,
            empName: emp.fullName,
            stationId: targetStationId,
          );
        }

        if (!mounted) return;
        if (isMgr || isSup) {
          tracker.currentRole = 'supervisor';
          tracker.currentHrmsRole = resolvedHrmsRole;
          tracker.currentHrmsZone = resolvedHrmsZone;
          ApiService.postLoginTrack(
            employeeId: emp.employeeId,
            fullName: emp.fullName,
            role: resolvedHrmsRole,
            zone: resolvedHrmsZone,
          );
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const SupervisorMonitorScreen()),
          );
        } else {
          tracker.currentHrmsRole = 'employee';
          tracker.currentHrmsZone = emp.assignedZone;
          final stnMatches =
              tracker.stations.where((s) => s.stationId == targetStationId);
          final stnLabel = stnMatches.isNotEmpty
              ? stnMatches.first.stationName
              : (emp.assignedStationName ?? '');
          ApiService.postLoginTrack(
            employeeId: emp.employeeId,
            fullName: emp.fullName,
            role: 'employee',
            zone: emp.assignedZone,
            stationName: stnLabel,
          );
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const EmployeeDutyScreen()),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Invalid Employee credentials. Please check your ID and Password.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.isAdminPortal;
    final isDark = context.isDark;
    final accentColor = isAdmin
        ? (isDark ? const Color(0xFF818CF8) : const Color(0xFF334155))
        : (isDark ? AppColors.accentCyan : AppColors.primary);

    return Scaffold(
      body: CinematicBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ThemeToggleButton(isCompact: true),
                          SizedBox(width: 8),
                          LanguageToggleButton(isCompact: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    CinematicEntrance(
                      index: 0,
                      child: Column(
                        children: [
                          Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                              width: 78,
                              height: 78,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: isAdmin
                                      ? const [
                                          Color(0xFF4F46E5),
                                          Color(0xFF1E293B)
                                        ]
                                      : const [
                                          AppColors.primary,
                                          AppColors.accent
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(22),
                                boxShadow: [
                                  BoxShadow(
                                    color: accentColor.withValues(
                                        alpha: isDark ? 0.40 : 0.28),
                                    blurRadius: 22,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: Icon(
                                isAdmin
                                    ? Icons.admin_panel_settings_rounded
                                    : Icons.hub_rounded,
                                color: Colors.white,
                                size: 38,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            tr('app_title'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .displayLarge
                                ?.copyWith(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: context.primaryText,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              LivePulseIndicator(color: accentColor, size: 7),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  isAdmin
                                      ? tr('admin_portal_subtitle')
                                      : tr('login_subtitle'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: context.secondaryText,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    CinematicEntrance(
                      index: 1,
                      child: FrostedGlassCard(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: context.softTint(accentColor,
                                        lightAlpha: 0.1, darkAlpha: 0.18),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    isAdmin
                                        ? Icons.shield_outlined
                                        : Icons.verified_user_outlined,
                                    color: accentColor,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isAdmin
                                            ? tr('admin_login_title')
                                            : tr('employee_login_title'),
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16.5,
                                            color: context.primaryText),
                                      ),
                                      Text(
                                        isAdmin
                                            ? tr('admin_login_desc')
                                            : tr('employee_login_desc'),
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: context.secondaryText),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            TextField(
                              controller: _loginIdCtrl,
                              decoration: InputDecoration(
                                labelText: isAdmin
                                    ? tr('admin_id_label')
                                    : tr('employee_id'),
                                hintText: isAdmin
                                    ? tr('admin_id_hint')
                                    : tr('employee_id_hint'),
                                prefixIcon: Icon(
                                    isAdmin
                                        ? Icons.admin_panel_settings_outlined
                                        : Icons.person_outline,
                                    size: 20),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordCtrl,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: tr('password'),
                                hintText: tr('password_hint'),
                                prefixIcon:
                                    const Icon(Icons.lock_outline, size: 20),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(() =>
                                      _obscurePassword = !_obscurePassword),
                                ),
                              ),
                              onSubmitted: (_) => _handleLogin(),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Checkbox(
                                    value: _rememberMe,
                                    activeColor: accentColor,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    onChanged: (val) {
                                      final nextVal = val ?? false;
                                      setState(() => _rememberMe = nextVal);
                                      if (!nextVal) {
                                        tracker.setRememberMeEnabled(false);
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () {
                                    final nextVal = !_rememberMe;
                                    setState(() => _rememberMe = nextVal);
                                    if (!nextVal) {
                                      tracker.setRememberMeEnabled(false);
                                    }
                                  },
                                  child: Text(
                                    'Remember Me',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: context.secondaryText,
                                        fontWeight: FontWeight.w500),
                                  ),
                                ),
                                const Spacer(),
                                if (!isAdmin)
                                  TextButton(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        FadeSlidePageRoute(
                                            builder: (_) =>
                                                const ForgotPasswordScreen()),
                                      );
                                    },
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(50, 30),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text('Forgot Password?',
                                        style: TextStyle(fontSize: 12)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              height: 50,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(
                                  colors: isAdmin
                                      ? const [
                                          Color(0xFF4F46E5),
                                          Color(0xFF1E293B)
                                        ]
                                      : const [
                                          AppColors.primary,
                                          AppColors.accent
                                        ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: accentColor.withValues(alpha: 0.32),
                                    blurRadius: 14,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: _handleLogin,
                                child: Text(
                                  isAdmin
                                      ? tr('sign_in_as_admin')
                                      : tr('sign_in'),
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!isAdmin) ...[
                      const SizedBox(height: 14),
                      CinematicEntrance(
                        index: 2,
                        child: Center(
                          child: OutlinedButton.icon(
                            onPressed: _openAdminLogin,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isDark
                                  ? const Color(0xFF818CF8)
                                  : const Color(0xFF334155),
                              side: BorderSide(color: context.borderColor),
                              backgroundColor: (isDark
                                      ? const Color(0xFF0F172A)
                                      : Colors.white)
                                  .withValues(alpha: 0.85),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 17),
                            label: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  tr('go_to_admin_login'),
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.arrow_forward_rounded,
                                    size: 15),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (isAdmin) ...[
                      const SizedBox(height: 14),
                      CinematicEntrance(
                        index: 2,
                        child: OutlinedButton(
                          onPressed: _openEmployeeLogin,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isDark
                                ? const Color(0xFF818CF8)
                                : const Color(0xFF334155),
                            side: BorderSide(color: context.borderColor),
                            backgroundColor: (isDark
                                    ? const Color(0xFF0F172A)
                                    : Colors.white)
                                .withValues(alpha: 0.85),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.verified_user_outlined,
                                  size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  tr('go_to_employee_login'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Icon(Icons.arrow_forward_rounded, size: 17),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                            foregroundColor: context.secondaryText),
                        icon: const Icon(Icons.cloud_sync_outlined, size: 16),
                        label: Text('Cloud Server: ${ApiService.baseUrl}',
                            style: const TextStyle(fontSize: 11)),
                        onPressed: _showServerConfigDialog,
                      ),
                    ),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: context.softTint(accentColor,
                              lightAlpha: 0.08, darkAlpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Text(
                          'KVM WFM • Version 1.3.0',
                          style: TextStyle(
                              fontSize: 11,
                              color: context.secondaryText,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showServerConfigDialog() {
    final serverUrlCtrl = TextEditingController(text: ApiService.baseUrl);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.dns, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Cloud Server Settings',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your live Hostinger API subdomain or backend URL so this phone syncs with your Hostinger database:',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: serverUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Backend API URL',
                hintText: 'e.g. https://api.yourdomain.com/api',
                prefixIcon: Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Default Localhost: http://10.0.2.2:5000/api (Emulator) or http://localhost:5000/api (Web)',
              style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newUrl = serverUrlCtrl.text.trim();
              if (newUrl.isNotEmpty) {
                setState(() {
                  ApiService.setServerUrl(newUrl);
                });
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Server endpoint updated to: $newUrl'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Save & Connect'),
          ),
        ],
      ),
    );
  }
}
