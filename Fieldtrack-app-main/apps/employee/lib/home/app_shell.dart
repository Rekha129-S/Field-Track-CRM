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

class MoreModulesPage extends StatelessWidget {
  const MoreModulesPage({
    super.key,
    required this.modules,
    this.onOpenProfile,
  });

  final List<ModuleChip> modules;
  final VoidCallback? onOpenProfile;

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
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1000
              ? 5
              : constraints.maxWidth >= 600
                  ? 4
                  : 3;
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            itemCount: modules.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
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
                  onTap: module.onTap,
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
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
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
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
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
          );
        },
      ),
    );
  }
}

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
