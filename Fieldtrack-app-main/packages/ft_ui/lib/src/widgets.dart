import 'package:flutter/material.dart';

import 'theme.dart';

class FtCard extends StatelessWidget {
  const FtCard({
    super.key,
    required this.child,
    this.padding,
    this.accentColor,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final dark = FtTheme.isDark(context);
    return Material(
      color: FtTheme.surface(context),
      elevation: 0,
      shadowColor: dark ? Colors.transparent : const Color(0x0C17365F),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        side: BorderSide(color: FtTheme.outline(context)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        child: Stack(
          children: [
            Padding(padding: padding ?? const EdgeInsets.all(16), child: child),
            if (accentColor != null)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 3,
                child: ColoredBox(color: accentColor!),
              ),
          ],
        ),
      ),
    );
  }
}

class FtSectionHeading extends StatelessWidget {
  const FtSectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: FtTheme.secondaryText(context)),
              ),
            ],
          ],
        ),
      ),
      if (action != null) action!,
    ],
  );
}

class FtIconSurface extends StatelessWidget {
  const FtIconSurface({
    super.key,
    required this.icon,
    this.size = 42,
    this.iconSize = 21,
    this.color,
    this.background,
    this.radius = 13,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color? color;
  final Color? background;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: background ?? FtTheme.surface(context),
      shape: BoxShape.circle,
    ),
    child: Icon(
      icon,
      color: color ??
          (FtTheme.isDark(context)
              ? const Color(0xFF8DB5FF)
              : FtTheme.emeraldDark),
      size: iconSize,
    ),
  );
}

class FtAppIcon extends StatelessWidget {
  const FtAppIcon(
    this.icon, {
    super.key,
    this.size,
    this.fill,
    this.weight,
    this.grade,
    this.opticalSize,
    this.color,
    this.shadows,
    this.semanticLabel,
    this.textDirection,
    this.applyTextScaling,
  });

  final IconData? icon;
  final double? size;
  final double? fill;
  final double? weight;
  final double? grade;
  final double? opticalSize;
  final Color? color;
  final List<Shadow>? shadows;
  final String? semanticLabel;
  final TextDirection? textDirection;
  final bool? applyTextScaling;

  @override
  Widget build(BuildContext context) {
    final iconSize = size ?? IconTheme.of(context).size ?? 24;
    return SizedBox(
      width: iconSize,
      height: iconSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FtTheme.surface(context),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            icon,
            size: size,
            color: color ??
                (FtTheme.isDark(context)
                    ? const Color(0xFF8DB5FF)
                    : FtTheme.emeraldDark),
            fill: fill,
            weight: weight,
            grade: grade,
            opticalSize: opticalSize,
            shadows: shadows,
            semanticLabel: semanticLabel,
            textDirection: textDirection,
            applyTextScaling: applyTextScaling,
          ),
        ),
      ),
    );
  }
}

class FtBrandTitle extends StatelessWidget {
  const FtBrandTitle({super.key, this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final title = onDark ? Colors.white : FtTheme.navy;
    final subtitle = onDark ? Colors.white70 : FtTheme.slate700;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Fildo',
          style: TextStyle(
            color: title,
            fontWeight: FontWeight.w800,
            fontSize: 20,
            height: 1.05,
          ),
        ),
        Text(
          'by OnTym',
          style: TextStyle(
            color: subtitle,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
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
          color: FtTheme.surface(context),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const FtAppIcon(
          Icons.location_on_rounded,
          color: FtTheme.emeraldDark,
          size: 25,
        ),
      ),
      const SizedBox(width: 11),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fildo',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: FtTheme.primaryText(context),
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'by OnTym',
            style: TextStyle(
              color: FtTheme.secondaryText(context),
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
      child: Text(
        label,
        style: TextStyle(color: fg, fontWeight: FontWeight.w600),
      ),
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
    final dark = FtTheme.isDark(context);
    return SizedBox(
      width: 126,
      height: 62,
      child: Material(
        color: selected
            ? (dark ? const Color(0xFF263B5B) : FtTheme.emeraldSoft)
            : FtTheme.surface(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? FtTheme.emerald : FtTheme.outline(context),
          ),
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
                    color: selected
                        ? (dark
                            ? const Color(0xFFB7D0FF)
                            : FtTheme.emeraldDark)
                        : FtTheme.secondaryText(context),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    color: selected
                        ? (dark
                            ? const Color(0xFFB7D0FF)
                            : FtTheme.emeraldDark)
                        : FtTheme.primaryText(context),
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
    this.avatarBackgroundColor = Colors.white,
    this.avatarForegroundColor = FtTheme.emeraldDark,
  });

  final VoidCallback onOpenProfile;
  final String displayName;
  final Color avatarBackgroundColor;
  final Color avatarForegroundColor;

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
            leading: FtAppIcon(Icons.person_outline_rounded),
            title: Text('Profile'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: CircleAvatar(
          radius: 18,
          backgroundColor: avatarBackgroundColor,
          child: Text(
            initial,
            style: TextStyle(
              color: avatarForegroundColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

/// Semantic colour tones shared by badges, tiles and accents.
enum FtBadgeTone { brand, success, warning, danger, info, violet, neutral }

({Color bg, Color fg}) _toneColors(FtBadgeTone tone) => switch (tone) {
  FtBadgeTone.brand => (bg: FtTheme.emeraldSoft, fg: FtTheme.emeraldDark),
  FtBadgeTone.success => (bg: FtTheme.successSoft, fg: FtTheme.success),
  FtBadgeTone.warning => (bg: FtTheme.warningSoft, fg: const Color(0xFFB45309)),
  FtBadgeTone.danger => (bg: FtTheme.dangerSoft, fg: const Color(0xFFB91C1C)),
  FtBadgeTone.info => (bg: FtTheme.infoSoft, fg: const Color(0xFF0369A1)),
  FtBadgeTone.violet => (bg: FtTheme.violetSoft, fg: const Color(0xFF5B21B6)),
  FtBadgeTone.neutral => (bg: const Color(0xFFEEF1F7), fg: FtTheme.slate700),
};

/// Pill-shaped status badge with semantic colours.
class FtBadge extends StatelessWidget {
  const FtBadge({
    super.key,
    required this.label,
    this.tone = FtBadgeTone.brand,
    this.icon,
    this.dense = false,
  });

  final String label;
  final FtBadgeTone tone;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = _toneColors(tone);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(FtTheme.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Container(
              width: dense ? 13 : 15,
              height: dense ? 13 : 15,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: FtAppIcon(
                icon,
                size: dense ? 9 : 11,
                color: FtTheme.emeraldDark,
              ),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: c.fg,
              fontSize: dense ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tappable info tile: leading tinted icon, title + subtitle, trailing chevron.
class FtInfoTile extends StatelessWidget {
  const FtInfoTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor = FtTheme.emeraldDark,
    this.iconBackground = FtTheme.emeraldSoft,
    this.accentColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color iconColor;
  final Color iconBackground;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(FtTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FtTheme.cardRadius),
            border: Border.all(color: FtTheme.border),
          ),
          child: Row(
            children: [
              FtIconSurface(
                icon: icon,
                color: iconColor,
                background: iconBackground,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: FtTheme.navy,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: FtTheme.slate700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  (onTap == null
                      ? const SizedBox.shrink()
                      : const FtAppIcon(Icons.chevron_right_rounded)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded section container with an optional header row + action.
class FtSectionCard extends StatelessWidget {
  const FtSectionCard({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.icon,
    this.action,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return FtCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  FtIconSurface(
                    icon: icon!,
                    size: 34,
                    iconSize: 18,
                    radius: 11,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title!,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            color: FtTheme.slate700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (action != null) action!,
              ],
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

/// Compact metric tile: tinted icon square, big value and label.
class FtMetricTile extends StatelessWidget {
  const FtMetricTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.accent = FtTheme.emerald,
    this.detail,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color accent;
  final String? detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        border: Border.all(color: FtTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (icon != null)
            FtIconSurface(
              icon: icon!,
              size: 38,
              iconSize: 19,
              radius: 12,
              color: accent,
              background: accent.withValues(alpha: 0.12),
            ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: FtTheme.navy,
              fontSize: 19,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: FtTheme.slate700,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 3),
            Text(
              detail!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: FtTheme.slate700, fontSize: 10.5),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        child: content,
      ),
    );
  }
}

/// Blue gradient hero header card used on home / module landing screens.
class FtHeroCard extends StatelessWidget {
  const FtHeroCard({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.trailing,
    this.child,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final Widget? trailing;
  final Widget? child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(FtTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        child: Ink(
          decoration: BoxDecoration(
            gradient: FtTheme.headerLinear,
            borderRadius: BorderRadius.circular(FtTheme.cardRadius),
            boxShadow: FtTheme.softShadow,
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (eyebrow != null) ...[
                            Text(
                              eyebrow!.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              subtitle!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
                if (child != null) ...[const SizedBox(height: 14), child!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FtSegment<T> {
  const FtSegment({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Pill segmented control (used for filters / range switchers).
class FtSegmentedControl<T> extends StatelessWidget {
  const FtSegmentedControl({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.scrollable = true,
    this.compact = false,
  });

  final List<FtSegment<T>> items;
  final T value;
  final ValueChanged<T> onChanged;
  final bool scrollable;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: scrollable ? MainAxisSize.min : MainAxisSize.max,
      children: [
        for (final item in items) ...[
          Flexible(
            fit: scrollable ? FlexFit.loose : FlexFit.tight,
            child: _segment(context, item),
          ),
          if (item != items.last) SizedBox(width: compact ? 4 : 8),
        ],
      ],
    );
    if (!scrollable) return row;
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: row);
  }

  Widget _segment(BuildContext context, FtSegment<T> item) {
    final selected = item.value == value;
    return Material(
      color: selected ? FtTheme.emerald : Colors.white,
      borderRadius: BorderRadius.circular(FtTheme.pillRadius),
      child: InkWell(
        onTap: () => onChanged(item.value),
        borderRadius: BorderRadius.circular(FtTheme.pillRadius),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 14,
            vertical: compact ? 6 : 9,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FtTheme.pillRadius),
            border: Border.all(
              color: selected ? FtTheme.emerald : FtTheme.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (item.icon != null) ...[
                Container(
                  width: compact ? 13 : 15,
                  height: compact ? 13 : 15,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: FtAppIcon(
                    item.icon,
                    size: compact ? 9 : 11,
                    color: FtTheme.emeraldDark,
                  ),
                ),
                SizedBox(width: compact ? 4 : 6),
              ],
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : FtTheme.slate900,
                  fontSize: compact ? 11 : 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded search input with a leading icon and optional clear button.
class FtSearchField extends StatelessWidget {
  const FtSearchField({
    super.key,
    required this.controller,
    this.hintText = 'Search',
    this.onChanged,
    this.onSubmitted,
    this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        filled: true,
        fillColor: Colors.white,
        prefixIcon: const FtAppIcon(Icons.search_rounded, size: 20),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const FtAppIcon(Icons.close_rounded, size: 18),
                onPressed: () {
                  controller.clear();
                  onChanged?.call('');
                  onClear?.call();
                },
              ),
        isDense: true,
      ),
    );
  }
}

/// Friendly empty state with icon, title, message and optional action.
class FtEmptyState extends StatelessWidget {
  const FtEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: FtAppIcon(icon, size: 36, color: FtTheme.emeraldDark),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: FtTheme.slate700, height: 1.4),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

/// Small uppercase label placed above form fields.
class FtFieldLabel extends StatelessWidget {
  const FtFieldLabel({super.key, required this.text, this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6, left: 2),
    child: RichText(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: FtTheme.slate700,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        children: [
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: FtTheme.danger),
            ),
        ],
      ),
    ),
  );
}
