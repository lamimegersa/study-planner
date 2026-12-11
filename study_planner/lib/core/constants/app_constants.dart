class AppConstants {
  AppConstants._();

  static const String appName = 'Study Planner';
  static const String tagline = 'Master coding with structured daily plans & offline lessons';

  // Responsive Breakpoints
  static const double phoneBreakpoint = 600.0;
  static const double tabletBreakpoint = 1024.0;
  static const double maxDesktopContentWidth = 1280.0;

  // Hive Box Names
  static const String settingsBox = 'sp_settings';
  static const String plansBox = 'sp_plans';
  static const String cpPlansBox = 'sp_cp_plans';
  static const String activityBox = 'sp_activity';

  // Default AI Backend Endpoint (optional Python FastAPI + LlamaIndex service)
  static const String defaultAiBackendUrl = 'http://localhost:8000';

  // Duration & animation timings (200-400ms smooth curves)
  static const Duration fastAnim = Duration(milliseconds: 200);
  static const Duration medAnim = Duration(milliseconds: 280);
  static const Duration slowAnim = Duration(milliseconds: 380);
}
