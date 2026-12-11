import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import 'glass_panel.dart';

class NavDestinationItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const NavDestinationItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

class ResponsiveScaffold extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final List<NavDestinationItem> destinations;
  final Widget body;
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  const ResponsiveScaffold({
    super.key,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.destinations,
    required this.body,
    required this.title,
    this.subtitle,
    this.actions,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width > AppConstants.tabletBreakpoint;
    final isTablet = width >= AppConstants.phoneBreakpoint && !isDesktop;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: soft.textMuted),
                  ),
              ],
            ),
          ),
          if (actions != null)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions!,
            ),
        ],
      ),
    );

    if (isDesktop) {
      return Scaffold(
        floatingActionButton: floatingActionButton,
        body: SafeArea(
          child: Row(
            children: [
              _DesktopSidebar(
                selectedIndex: selectedIndex,
                onSelectIndex: onSelectIndex,
                destinations: destinations,
              ),
              Expanded(
                child: Column(
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppConstants.maxDesktopContentWidth),
                        child: header,
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: AppConstants.maxDesktopContentWidth),
                          child: body,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (isTablet) {
      return Scaffold(
        floatingActionButton: floatingActionButton,
        body: SafeArea(
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                child: GlassPanel(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  borderRadius: 24,
                  child: NavigationRail(
                    backgroundColor: Colors.transparent,
                    selectedIndex: selectedIndex,
                    onDestinationSelected: onSelectIndex,
                    labelType: NavigationRailLabelType.all,
                    selectedIconTheme: IconThemeData(color: soft.primary),
                    selectedLabelTextStyle: TextStyle(color: soft.primary, fontWeight: FontWeight.w600, fontSize: 12),
                    unselectedLabelTextStyle: TextStyle(color: soft.textMuted, fontSize: 11),
                    leading: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: CircleAvatar(
                        backgroundColor: soft.primary,
                        child: const Icon(Icons.bolt_rounded, color: Colors.white),
                      ),
                    ),
                    destinations: destinations
                        .map(
                          (d) => NavigationRailDestination(
                            icon: Icon(d.icon),
                            selectedIcon: Icon(d.activeIcon),
                            label: Text(d.label),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    header,
                    Expanded(child: body),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Phone (< 600px)
    final phoneCount = destinations.length > 5 ? 5 : destinations.length;
    final phoneSelected = selectedIndex < phoneCount ? selectedIndex : 0;
    return Scaffold(
      floatingActionButton: floatingActionButton,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            header,
            Expanded(child: body),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: GlassPanel(
          padding: EdgeInsets.zero,
          borderRadius: 24,
          child: NavigationBar(
            height: 68,
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedIndex: phoneSelected,
            onDestinationSelected: onSelectIndex,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: destinations
                .take(phoneCount)
                .map(
                  (d) => NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.activeIcon, color: soft.primary),
                    label: d.label,
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final List<NavDestinationItem> destinations;

  const _DesktopSidebar({
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.destinations,
  });

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    return Container(
      width: 244,
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: soft.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: soft.borderSubtle),
        boxShadow: soft.raisedShadows(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: soft.primary,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(color: soft.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                child: const Icon(Icons.bolt_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Study Planner', style: Theme.of(context).textTheme.titleMedium),
                    Text('Code & CP Tracks', style: TextStyle(fontSize: 11, color: soft.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              itemCount: destinations.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final item = destinations[index];
                final active = index == selectedIndex;
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onSelectIndex(index),
                  child: AnimatedContainer(
                    duration: AppConstants.fastAnim,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: active ? soft.primary.withValues(alpha: 0.14) : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active ? soft.primary.withValues(alpha: 0.35) : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          active ? item.activeIcon : item.icon,
                          size: 20,
                          color: active ? soft.primary : soft.textMuted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                              color: active ? soft.primary : soft.textPrimary,
                            ),
                          ),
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
    );
  }
}
