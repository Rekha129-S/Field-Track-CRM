import 'package:flutter/material.dart';
import 'package:ft_ui/ft_ui.dart' show FtAppIcon, FtTheme;

const premiumFormBlue = Color(0xFF1768F2);
const premiumFormPurple = Color(0xFF5C91F2);
const premiumFormInk = Color(0xFF17233A);
const premiumFormMuted = Color(0xFF66758B);
const premiumFormCanvas = Colors.white;

class PremiumFormTheme extends StatelessWidget {
  const PremiumFormTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFDCE4F0)),
    );
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: premiumFormBlue,
          secondary: premiumFormPurple,
        ),
        scaffoldBackgroundColor: premiumFormCanvas,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: premiumFormBlue, width: 1.5),
          ),
          errorBorder: border.copyWith(
            borderSide: const BorderSide(color: Color(0xFFDC2626)),
          ),
          focusedErrorBorder: border.copyWith(
            borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.5),
          ),
          labelStyle: const TextStyle(color: premiumFormMuted),
          prefixIconColor: premiumFormBlue,
        ),
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: premiumFormBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
          iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
          actionsIconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: premiumFormBlue,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      child: child,
    );
  }
}

class PremiumFormHeader extends StatelessWidget {
  const PremiumFormHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.badge,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? badge;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(13),
            ),
            child: FtAppIcon(icon, color: premiumFormBlue, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: premiumFormInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: premiumFormMuted,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                badge!,
                style: const TextStyle(
                  color: premiumFormBlue,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      );
}

class VisitFlowHero extends StatelessWidget {
  const VisitFlowHero({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.mapIllustration = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool mapIllustration;

  @override
  Widget build(BuildContext context) => Container(
        height: mapIllustration ? 122 : 96,
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0756C9), Color(0xFF1474F5)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22145DBB),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Container(
              width: mapIllustration ? 58 : 48,
              height: mapIllustration ? 58 : 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .2),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: .3)),
              ),
              child: FtAppIcon(
                icon,
                color: Colors.white,
                size: mapIllustration ? 34 : 27,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mapIllustration
                        ? const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.2,
                          )
                        : const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.2,
                          ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: mapIllustration
                        ? const TextStyle(
                            color: Color(0xFFF0F6FF),
                            fontSize: 13,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                          )
                        : const TextStyle(
                            color: Color(0xFFF0F6FF),
                            fontSize: 11,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                          ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: mapIllustration ? 112 : 82,
              height: mapIllustration ? 94 : 72,
              child: mapIllustration
                  ? const _VisitMapHeroArtwork()
                  : const _VisitCalendarHeroArtwork(),
            ),
          ],
        ),
      );
}

class _VisitCalendarHeroArtwork extends StatelessWidget {
  const _VisitCalendarHeroArtwork();

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 58,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFF9FCFF),
              borderRadius: BorderRadius.circular(9),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33052C71),
                  blurRadius: 5,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  height: 12,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCEBFF),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(9),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: GridView.count(
                      crossAxisCount: 3,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      physics: const NeverScrollableScrollPhysics(),
                      children: List.generate(
                        6,
                        (_) => DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFB8D7FF),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 18,
            top: 3,
            child: _CalendarRing(),
          ),
          Positioned(
            right: 12,
            top: 3,
            child: _CalendarRing(),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x33052C71),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: EdgeInsets.all(5),
                child: FtAppIcon(
                  Icons.access_time_rounded,
                  color: Color(0xFF0756C9),
                  size: 23,
                ),
              ),
            ),
          ),
        ],
      );
}

class _CalendarRing extends StatelessWidget {
  const _CalendarRing();

  @override
  Widget build(BuildContext context) => Container(
        width: 5,
        height: 12,
        decoration: BoxDecoration(
          color: const Color(0xFF8FBFFF),
          borderRadius: BorderRadius.circular(4),
        ),
      );
}

class _VisitMapHeroArtwork extends StatelessWidget {
  const _VisitMapHeroArtwork();

  @override
  Widget build(BuildContext context) => const Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _VisitMapHeroPainter()),
          ),
          Positioned(
            right: 10,
            top: 0,
            child: FtAppIcon(
              Icons.location_on_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
        ],
      );
}

class _VisitMapHeroPainter extends CustomPainter {
  const _VisitMapHeroPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final map = Path()
      ..moveTo(3, size.height * .52)
      ..lineTo(size.width * .25, size.height * .28)
      ..lineTo(size.width * .51, size.height * .43)
      ..lineTo(size.width * .75, size.height * .22)
      ..lineTo(size.width - 3, size.height * .47)
      ..lineTo(size.width * .73, size.height * .78)
      ..lineTo(size.width * .5, size.height * .63)
      ..lineTo(size.width * .24, size.height * .83)
      ..close();
    canvas.drawShadow(map, const Color(0x44052C71), 4, true);
    canvas.drawPath(
      map,
      Paint()..color = const Color(0xFFF7FBFF).withValues(alpha: .96),
    );
    final foldPaint = Paint()
      ..color = const Color(0xFFBCD9FF)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    canvas
      ..drawLine(
        Offset(size.width * .25, size.height * .28),
        Offset(size.width * .24, size.height * .83),
        foldPaint,
      )
      ..drawLine(
        Offset(size.width * .51, size.height * .43),
        Offset(size.width * .5, size.height * .63),
        foldPaint,
      )
      ..drawLine(
        Offset(size.width * .75, size.height * .22),
        Offset(size.width * .73, size.height * .78),
        foldPaint,
      );
  }

  @override
  bool shouldRepaint(covariant _VisitMapHeroPainter oldDelegate) => false;
}

class PremiumSectionCard extends StatelessWidget {
  const PremiumSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
    this.badge,
    this.titleDetail,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final String? subtitle;
  final String? badge;
  final String? titleDetail;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE4EAF3)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0817355F),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF0FF),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: FtAppIcon(icon, color: premiumFormBlue, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: title,
                              style: const TextStyle(
                                color: premiumFormInk,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (titleDetail != null)
                              TextSpan(
                                text: ' $titleDetail',
                                style: const TextStyle(
                                  color: premiumFormInk,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            color: premiumFormMuted,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                if (badge != null)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCEEFF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: premiumFormBlue,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      );
}

class PremiumFormError extends StatelessWidget {
  const PremiumFormError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1F1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FtAppIcon(
              Icons.error_outline_rounded,
              color: Color(0xFFB91C1C),
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Color(0xFF991B1B),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
}

class PremiumStickyAction extends StatelessWidget {
  const PremiumStickyAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isLoading = false,
    this.large = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool large;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Container(
          padding:
              EdgeInsets.fromLTRB(large ? 18 : 16, 10, large ? 18 : 16, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Color(0x1517233A),
                blurRadius: 12,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: FilledButton.icon(
            onPressed: isLoading ? null : onPressed,
            style: large
                ? FilledButton.styleFrom(
                    backgroundColor: premiumFormBlue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(62),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  )
                : null,
            icon: isLoading
                ? const SizedBox.square(
                    dimension: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : FtAppIcon(icon),
            label: Text(isLoading ? 'Please wait…' : label),
          ),
        ),
      );
}
