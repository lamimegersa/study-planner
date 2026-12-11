import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late TextEditingController _nameCtrl;
  late TextEditingController _urlCtrl;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _nameCtrl = TextEditingController(text: settings.userName);
    _urlCtrl = TextEditingController(text: settings.aiBackendUrl);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmReset() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset All Progress?'),
        content: const Text(
          'This clears all Study Plans, Competitive Programming plans, and activity history from local storage.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reset All')),
        ],
      ),
    );
    if (confirm != true) return;
    await ref.read(storageRepositoryProvider).resetAll();
    await ref.read(plansProvider.notifier).clearAll();
    await ref.read(cpPlansProvider.notifier).clearAll();
    await ref.read(activityProvider.notifier).reset();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All local Study Planner & CP data reset.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final settings = ref.watch(settingsProvider);
    final isDark = settings.themeMode == ThemeMode.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Appearance & Profile', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dark Mode'),
                subtitle: Text(
                  isDark ? 'Deep soft slate theme active' : 'Bright soft pastel UI active',
                  style: TextStyle(fontSize: 12, color: soft.textMuted),
                ),
                secondary: Icon(isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded, color: soft.primary),
                value: isDark,
                onChanged: (v) => ref.read(settingsProvider.notifier).setDarkMode(v),
              ),
              const Divider(height: 22),
              Text('Display Name', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(hintText: 'Your name'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SoftButton(
                    label: 'Save',
                    onPressed: () async {
                      await ref.read(settingsProvider.notifier).updateUserName(_nameCtrl.text);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Display name saved')),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Optional AI Study Assistant Backend', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Connect to the optional Python FastAPI + LlamaIndex RAG backend, or keep local offline RAG enabled.',
                style: TextStyle(fontSize: 12.5, color: soft.textMuted),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Prefer Remote Python RAG Backend'),
                subtitle: const Text('Automatically falls back to built-in local RAG if unreachable'),
                value: settings.useRemoteAi,
                onChanged: (v) => ref.read(settingsProvider.notifier).updateAiConfig(
                      url: _urlCtrl.text,
                      useRemote: v,
                    ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _urlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Backend URL',
                        hintText: 'http://localhost:8000',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SoftButton(
                    label: 'Apply',
                    variant: SoftButtonVariant.subtle,
                    onPressed: () async {
                      await ref.read(settingsProvider.notifier).updateAiConfig(
                            url: _urlCtrl.text,
                            useRemote: settings.useRemoteAi,
                          );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('AI endpoint updated')),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SoftCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reset Local Storage', style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      'Clears saved plans, CP problems, and streak activity from Hive.',
                      style: TextStyle(fontSize: 12.5, color: soft.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SoftButton(
                label: 'Reset',
                icon: Icons.delete_forever_rounded,
                variant: SoftButtonVariant.danger,
                onPressed: _confirmReset,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
