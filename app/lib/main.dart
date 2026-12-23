import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/theme_service.dart';
import 'core/localization/language_service.dart';
import 'core/widgets/cinematic_ui.dart';
import 'data/services/tracker_service.dart';
import 'screens/login_screen.dart';
import 'screens/supervisor_monitor_screen.dart';
import 'screens/employee_duty_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ThemeService();
  runApp(const SimpleTrackerApp());
}

class SimpleTrackerApp extends StatelessWidget {
  const SimpleTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([LanguageService(), ThemeService()]),
      builder: (context, _) {
        return MaterialApp(
          title: tr('app_title'),
          debugShowCheckedModeBanner: false,
          themeMode: ThemeService().themeMode,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeAnimationDuration: const Duration(milliseconds: 300),
          themeAnimationCurve: Curves.easeOutCubic,
          home: const SessionGate(),
        );
      },
    );
  }
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<Map<String, dynamic>?> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _sessionFuture = TrackerService().getActiveSession();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: CinematicBackdrop(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.85, end: 1.0),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutBack,
                      builder: (_, s, child) => Transform.scale(scale: s, child: child),
                      child: Container(
                        width: 82,
                        height: 82,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.primary, AppColors.accent],
                          ),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withOpacity(0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.hub_rounded, color: Colors.white, size: 42),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      tr('app_title'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                        color: context.primaryText,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const LivePulseIndicator(color: AppColors.accentCyan, size: 7),
                        const SizedBox(width: 8),
                        Text(
                          'Initializing command portal...',
                          style: TextStyle(color: context.secondaryText, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: 140,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          minHeight: 3.5,
                          backgroundColor: context.borderColor,
                          color: AppColors.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final session = snapshot.data;
        if (session != null) {
          final role = session['role'];
          if (role == 'supervisor') {
            return const SupervisorMonitorScreen();
          } else if (role == 'employee') {
            return const EmployeeDutyScreen();
          }
        }

        return const SimpleLoginScreen();
      },
    );
  }
}
