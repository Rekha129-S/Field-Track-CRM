import 'package:flutter/material.dart';

import 'theme.dart';

class FtCard extends StatelessWidget {
  const FtCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      shadowColor: const Color(0x10102744),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        side: const BorderSide(color: FtTheme.border),
      ),
      child: Padding(
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

class FtBrandLockup extends StatelessWidget {
  const FtBrandLockup({super.key, this.centered = false});

  final bool centered;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: centered ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF173B8F), FtTheme.emerald],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.location_on_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 11),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FieldTrack',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: FtTheme.navy,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Field teams in motion',
                style: TextStyle(
                  color: FtTheme.slate700,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      );
}

class FtStatusChip extends StatelessWidget {
  const FtStatusChip({super.key, required this.label, this.ok = true});

  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final bg = ok ? FtTheme.successSoft : Colors.orange.shade100;
    final fg = ok ? FtTheme.success : Colors.orange.shade900;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child:
          Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

class FtCountFilterCard extends StatelessWidget {
  const FtCountFilterCard({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected ? FtTheme.emerald : FtTheme.border;
    return SizedBox(
      width: 126,
      height: 62,
      child: Material(
        color: selected ? FtTheme.emeraldSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? FtTheme.emeraldDark : FtTheme.slate700,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    color: selected ? FtTheme.emeraldDark : FtTheme.slate900,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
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

class FtProfileMenuButton extends StatelessWidget {
  const FtProfileMenuButton({
    super.key,
    required this.onOpenProfile,
    this.displayName = 'Employee',
  });

  final VoidCallback onOpenProfile;
  final String displayName;

  @override
  Widget build(BuildContext context) {
    final name = displayName.trim();
    final initial = name.isEmpty ? 'E' : name[0].toUpperCase();
    return PopupMenuButton<String>(
      tooltip: 'Profile menu',
      onSelected: (value) {
        if (value == 'profile') onOpenProfile();
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'profile',
          child: ListTile(
            leading: Icon(Icons.person_outline_rounded),
            title: Text('Profile'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: CircleAvatar(
          radius: 19,
          backgroundColor: FtTheme.emerald,
          child: Text(
            initial,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
