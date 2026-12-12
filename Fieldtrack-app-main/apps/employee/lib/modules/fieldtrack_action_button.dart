import 'package:flutter/material.dart';

class FieldTrackActionButton extends StatelessWidget {
  const FieldTrackActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 176,
        height: 40,
        child: FloatingActionButton.extended(
          onPressed: onPressed,
          tooltip: tooltip ?? label,
          backgroundColor: const Color(0xFF1768F2),
          foregroundColor: Colors.white,
          elevation: 4,
          shape: const StadiumBorder(),
          label: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
}
