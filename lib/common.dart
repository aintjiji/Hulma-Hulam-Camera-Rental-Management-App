import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';

/// Cream gradient behind every screen (the prototype's warm backdrop).
class AppBackdrop extends StatelessWidget {
  final Widget child;
  const AppBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kCreamLight, kCream, Color(0xFFEAD9B8)],
          ),
        ),
        child: child,
      );
}

/// Frosted "glass" card used across all screens.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.55),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(0.7)),
          boxShadow: [
            BoxShadow(
              color: Colors.brown.withOpacity(0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.18),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

Color statusColor(RentalStatus s) => switch (s) {
      RentalStatus.reserved => const Color(0xFFE08A1E),
      RentalStatus.ongoing => const Color(0xFF2E9E4F),
      RentalStatus.returned => const Color(0xFF5B6B7A),
      RentalStatus.cancelled => const Color(0xFFB3261E),
    };

class StatusPill extends StatelessWidget {
  final RentalStatus status;
  const StatusPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) => Pill(status.label, statusColor(status));
}

class GearThumb extends StatelessWidget {
  final Gear? gear;
  final double size;
  const GearThumb({super.key, this.gear, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final url = gear?.photoUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: kInk.withOpacity(0.85),
        child: url != null && url.isNotEmpty
            ? Image.network(url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.photo_camera, color: Colors.white70))
            : const Icon(Icons.photo_camera, color: Colors.white70),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String message;
  const EmptyState(this.message, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Center(child: Text(message, style: const TextStyle(color: Colors.black45))),
      );
}

class PrimaryFab extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  const PrimaryFab({super.key, required this.icon, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: kCrimson,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          ),
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      );
}
