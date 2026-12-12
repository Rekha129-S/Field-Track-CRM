import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

import '../localization/employee_strings.dart';

/// Shared horizontal module chip + compact face action strip for a cohesive app shell.
class ModuleChip {
  const ModuleChip({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
    this.detail,
  });

  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? detail;
}

class HorizontalModulesBar extends StatelessWidget {
  const HorizontalModulesBar({super.key, required this.modules});

  final List<ModuleChip> modules;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: modules.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final m = modules[i];
          return ActionChip(
            avatar: FtAppIcon(m.icon, size: 18, color: FtTheme.emeraldDark),
            label: Text(m.label),
            onPressed: m.onTap,
            backgroundColor: FtTheme.surface(context),
            side: BorderSide(color: FtTheme.outline(context)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          );
        },
      ),
    );
  }
}

class FieldTrackMainNavigationBar extends StatelessWidget {
  const FieldTrackMainNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.indicatorColor,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Color? indicatorColor;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: FtTheme.surface(context),
          border: Border(top: BorderSide(color: FtTheme.outline(context))),
        ),
        child: NavigationBar(
          height: 68,
          selectedIndex: selectedIndex,
          backgroundColor: FtTheme.surface(context),
          indicatorColor: indicatorColor ??
              (FtTheme.isDark(context)
                  ? const Color(0xFF263B5B)
                  : FtTheme.emeraldSoft),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: onDestinationSelected,
          destinations: [
            NavigationDestination(
              icon: FtAppIcon(Icons.home_outlined),
              selectedIcon: FtAppIcon(Icons.home_rounded),
              label: employeeText(context, 'Home'),
            ),
            NavigationDestination(
              icon: FtAppIcon(Icons.people_outline_rounded),
              selectedIcon: FtAppIcon(Icons.people_rounded),
              label: employeeText(context, 'Leads'),
            ),
            NavigationDestination(
              icon: FtAppIcon(Icons.place_outlined),
              selectedIcon: FtAppIcon(Icons.place_rounded),
              label: employeeText(context, 'Visits'),
            ),
            NavigationDestination(
              icon: FtAppIcon(Icons.handshake_outlined),
              selectedIcon: FtAppIcon(Icons.handshake_rounded),
              label: employeeText(context, 'Deals'),
            ),
            NavigationDestination(
              icon: FtAppIcon(Icons.grid_view_outlined),
              selectedIcon: FtAppIcon(Icons.grid_view_rounded),
              label: employeeText(context, 'More'),
            ),
          ],
        ),
      );
}

class MoreModulesPage extends StatelessWidget {
  const MoreModulesPage({
    super.key,
    required this.modules,
    this.onOpenProfile,
    this.onNavigate,
  });

  final List<ModuleChip> modules;
  final VoidCallback? onOpenProfile;
  final ValueChanged<int>? onNavigate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.canvas(context),
      appBar: AppBar(
        title: Text(employeeText(context, 'Explore')),
        actions: [
          if (onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: onOpenProfile!,
              avatarBackgroundColor: const Color(0xFF1768F2),
              avatarForegroundColor: Colors.white,
            ),
        ],
      ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 600
          ? FieldTrackMainNavigationBar(
              selectedIndex: 4,
              onDestinationSelected: (index) {
                if (index == 4) return;
                if (onNavigate != null) {
                  onNavigate!(index);
                } else if (index == 0) {
                  Navigator.of(context).maybePop();
                }
              },
            )
          : null,
      body: _MoreModuleGrid(modules: modules),
    );
  }
}

class MoreModulesBottomSheet extends StatelessWidget {
  const MoreModulesBottomSheet({
    super.key,
    required this.modules,
    this.onOpenProfile,
  });

  final List<ModuleChip> modules;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final columns = _moreModuleColumns(size.width);
    final rows = (modules.length + columns - 1) ~/ columns;
    final gridHeight = rows == 0 ? 0 : rows * 100 + (rows - 1) * 10 + 36;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final desiredHeight = 92 + gridHeight + bottomInset;
    final maxHeight = size.height * 0.88;
    final sheetHeight = desiredHeight < maxHeight ? desiredHeight : maxHeight;

    return SizedBox(
      height: sheetHeight,
      child: Material(
        color: FtTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Close modules',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const FtAppIcon(Icons.arrow_back_rounded),
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    Expanded(
                      child: Text(
                        'Explore FieldTrack',
                        style: TextStyle(
                          color: FtTheme.primaryText(context),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (onOpenProfile != null)
                      FtProfileMenuButton(
                        displayName: FtSupabase.user?.email ?? 'Employee',
                        onOpenProfile: onOpenProfile!,
                        avatarBackgroundColor: const Color(0xFF1768F2),
                        avatarForegroundColor: Colors.white,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: _MoreModuleGrid(
                  modules: modules,
                  onSelect: (module) =>
                      Navigator.of(context).pop<ModuleChip>(module),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreModuleGrid extends StatelessWidget {
  const _MoreModuleGrid({
    required this.modules,
    this.onSelect,
  });

  final List<ModuleChip> modules;
  final ValueChanged<ModuleChip>? onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
          itemCount: modules.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _moreModuleColumns(constraints.maxWidth),
            mainAxisExtent: 100,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemBuilder: (context, index) {
            final module = modules[index];
            return Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(FtTheme.cardRadius),
                onTap:
                    onSelect == null ? module.onTap : () => onSelect!(module),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FtIconSurface(
                        icon: module.icon,
                        size: 36,
                        iconSize: 18,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        module.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: FtTheme.primaryText(context),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
}

int _moreModuleColumns(double width) => width >= 1000
    ? 5
    : width >= 600
        ? 4
        : 3;

class FaceActionStrip extends StatelessWidget {
  const FaceActionStrip({
    super.key,
    required this.enrolled,
    required this.checkedIn,
    required this.statusLabel,
    required this.statusOk,
    required this.subtitle,
    required this.onCheckIn,
    required this.onCheckOut,
    this.statusAvailable = true,
    this.onRetry,
    this.compact = false,
  });

  final bool enrolled;
  final bool checkedIn;
  final String statusLabel;
  final bool statusOk;
  final String subtitle;
  final VoidCallback? onCheckIn;
  final VoidCallback? onCheckOut;
  final bool statusAvailable;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      final Widget button;
      if (checkedIn) {
        button = OutlinedButton.icon(
          onPressed: onCheckOut,
          icon: const Icon(Icons.logout_rounded, size: 16),
          label: Text(employeeText(context, 'Check Out')),
          style: OutlinedButton.styleFrom(
            foregroundColor: FtTheme.emeraldDark,
            backgroundColor: const Color(0xFFEAF3FF),
            side: BorderSide.none,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      } else if (!statusAvailable) {
        button = OutlinedButton(
          onPressed: onRetry,
          child: Text(employeeText(context, 'Retry')),
        );
      } else if (enrolled) {
        button = FilledButton.icon(
          onPressed: onCheckIn,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF168DF4),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: const Icon(Icons.center_focus_strong_rounded, size: 18),
          label: Text(employeeText(context, 'Check In')),
        );
      } else {
        button = Center(
          child: Text(
            employeeText(context, 'Admin setup required'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      }
      return SizedBox(
        width: 112,
        height: 48,
        child: button,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              employeeText(context, 'Attendance today'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const Spacer(),
            FtStatusChip(label: statusLabel, ok: statusOk),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(
            color: enrolled ? FtTheme.emeraldDark : FtTheme.slate700,
            fontWeight: enrolled ? FontWeight.w600 : FontWeight.normal,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 14),
        if (enrolled)
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onCheckIn,
                  style: FilledButton.styleFrom(
                    backgroundColor: FtTheme.success,
                  ),
                  child: Text(employeeText(
                    context,
                    checkedIn ? 'Checked in' : 'Check in',
                  )),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onCheckOut,
                  child: Text(employeeText(context, 'Check out')),
                ),
              ),
            ],
          )
        else if (!statusAvailable)
          OutlinedButton(
            onPressed: onRetry,
            child: Text(employeeText(context, 'Retry face status')),
          )
        else
          Text(
            employeeText(
                context, 'Ask your administrator to register your face.'),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

/// Compact camera preview frame used by face pages.
class FacePreviewFrame extends StatelessWidget {
  const FacePreviewFrame({super.key, required this.child, this.height = 220});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FtCard(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: child,
        ),
      ),
    );
  }
}
