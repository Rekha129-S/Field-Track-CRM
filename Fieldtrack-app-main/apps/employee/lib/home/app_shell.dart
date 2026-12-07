import 'package:flutter/material.dart';
import 'package:ft_ui/ft_ui.dart';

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
            avatar: Icon(m.icon, size: 18, color: FtTheme.emeraldDark),
            label: Text(m.label),
            onPressed: m.onTap,
            backgroundColor: Colors.white,
            side: const BorderSide(color: FtTheme.border),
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
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) => NavigationBar(
        height: 66,
        selectedIndex: selectedIndex,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE2EAFF),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: onDestinationSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Leads',
          ),
          NavigationDestination(
            icon: Icon(Icons.place_outlined),
            selectedIcon: Icon(Icons.place_rounded),
            label: 'Visits',
          ),
          NavigationDestination(
            icon: Icon(Icons.handshake_outlined),
            selectedIcon: Icon(Icons.handshake_rounded),
            label: 'Deals',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'More',
          ),
        ],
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
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: const Text('Explore FieldTrack'),
        actions: [
          if (onOpenProfile != null)
            FtProfileMenuButton(
              displayName: 'Employee',
              onOpenProfile: onOpenProfile!,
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
    final gridHeight = rows == 0 ? 0 : rows * 124 + (rows - 1) * 12 + 36;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final desiredHeight = 92 + gridHeight + bottomInset;
    final maxHeight = size.height * 0.88;
    final sheetHeight = desiredHeight < maxHeight ? desiredHeight : maxHeight;

    return SizedBox(
      height: sheetHeight,
      child: Material(
        color: Colors.white,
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
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: FtTheme.slate700,
                    ),
                    const Expanded(
                      child: Text(
                        'Explore FieldTrack',
                        style: TextStyle(
                          color: FtTheme.slate900,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (onOpenProfile != null)
                      FtProfileMenuButton(
                        displayName: 'Employee',
                        onOpenProfile: onOpenProfile!,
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: modules.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _moreModuleColumns(constraints.maxWidth),
            mainAxisExtent: 124,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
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
                    horizontal: 8,
                    vertical: 12,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: FtTheme.emeraldSoft,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          module.icon,
                          color: FtTheme.emeraldDark,
                          size: 23,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        module.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: FtTheme.slate900,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (module.detail != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          module.detail!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: FtTheme.slate700,
                                    fontSize: 10,
                                  ),
                        ),
                      ],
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
    required this.onRegister,
    required this.onCheckIn,
    required this.onCheckOut,
    this.registerLabel,
    this.statusAvailable = true,
    this.onRetry,
    this.compact = false,
  });

  final bool enrolled;
  final bool checkedIn;
  final String statusLabel;
  final bool statusOk;
  final String subtitle;
  final VoidCallback? onRegister;
  final VoidCallback? onCheckIn;
  final VoidCallback? onCheckOut;
  final String? registerLabel;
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
          label: const Text('Check Out'),
          style: OutlinedButton.styleFrom(
            foregroundColor: FtTheme.emeraldDark,
            backgroundColor: const Color(0xFFEAF3FF),
            side: BorderSide.none,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            textStyle: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      } else if (!statusAvailable) {
        button = OutlinedButton(
          onPressed: onRetry,
          child: const Text('Retry'),
        );
      } else if (enrolled) {
        button = FilledButton(
          onPressed: onCheckIn,
          child: const Text('Check In'),
        );
      } else {
        button = FilledButton(
          onPressed: onRegister,
          child: const Text('Register'),
        );
      }
      return SizedBox(
        width: 104,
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
              'Attendance today',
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
                  child: Text(checkedIn ? 'Checked in' : 'Check in'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onCheckOut,
                  child: const Text('Check out'),
                ),
              ),
            ],
          )
        else if (!statusAvailable)
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('Retry face status'),
          )
        else
          FilledButton(
            onPressed: onRegister,
            child: Text(registerLabel ?? 'Register face'),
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
