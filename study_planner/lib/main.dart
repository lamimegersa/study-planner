import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app_shell.dart';
import 'core/constants/app_constants.dart';
import 'core/state/app_providers.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/storage_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageRepo = await StorageRepository.initHive();
  runApp(
    ProviderScope(
      overrides: [
        storageRepositoryProvider.overrideWithValue(storageRepo),
      ],
      child: const StudyPlannerApp(),
    ),
  );
}

class StudyPlannerApp extends ConsumerWidget {
  final bool useGoogleFonts;

  const StudyPlannerApp({super.key, this.useGoogleFonts = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(useGoogleFonts: useGoogleFonts),
      darkTheme: AppTheme.dark(useGoogleFonts: useGoogleFonts),
      themeMode: themeMode,
      home: const StudyPlannerShell(),
    );
  }
}
