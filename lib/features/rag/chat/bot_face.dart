// The assistant's face (design Bot.dc.html): a round field of three soft colour blobs (orange, violet, sky) over the
// petrol, a white ring, two white eyes with dark pupils and a smile, under a petrol glow. Drawn in a 64 x 64 box and
// scaled to [size]; the resting pose (the design's gaze / wink / blink animation is decoration only). One widget for
// the floating assistant, the assistant page, its answers and the subject assistant panel.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

class BotFace extends StatelessWidget {
  const BotFace({super.key, this.size = 64, this.glow = true});

  final double size;

  /// The soft petrol shadow under the face (off on tiny avatars).
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: BotFacePainter(
            base: c.primary,
            orange: kit.hotA,
            violet: kit.accent(AppAccent.grape).color,
            sky: kit.accent(AppAccent.sky).color,
            ring: c.onHero,
            ink: c.textDark,
            glow: glow ? c.primary : null,
          ),
        ),
      ),
    );
  }
}

class BotFacePainter extends CustomPainter {
  const BotFacePainter({required this.base, required this.orange, required this.violet, required this.sky, required this.ring, required this.ink, this.glow});

  final Color base, orange, violet, sky, ring, ink;
  final Color? glow;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 64;
    canvas.save();
    canvas.scale(k);
    if (glow != null) {
      canvas.drawCircle(
        const Offset(32, 42),
        30,
        Paint()
          ..color = glow!.withValues(alpha: .35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(32, 32), radius: 31)));
    canvas.drawRect(const Rect.fromLTWH(0, 0, 64, 64), Paint()..color = base);
    final blur = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawCircle(const Offset(18, 50), 22, Paint()..color = orange..maskFilter = blur);
    canvas.drawCircle(const Offset(48, 14), 22, Paint()..color = violet..maskFilter = blur);
    canvas.drawCircle(const Offset(50, 52), 10, Paint()..color = sky..maskFilter = blur);
    canvas.restore();
    canvas.drawCircle(
      const Offset(32, 32),
      30.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring.withValues(alpha: .85),
    );
    final white = Paint()..color = ring;
    canvas.drawOval(Rect.fromCenter(center: const Offset(23, 29), width: 13, height: 14), white);
    canvas.drawOval(Rect.fromCenter(center: const Offset(41, 29), width: 13, height: 14), white);
    final pupil = Paint()..color = ink;
    canvas.drawCircle(const Offset(23, 29), 3, pupil);
    canvas.drawCircle(const Offset(41, 29), 3, pupil);
    canvas.drawPath(
      Path()
        ..moveTo(24, 42)
        ..quadraticBezierTo(32, 48, 40, 42),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = ring,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(BotFacePainter old) =>
      old.base != base || old.orange != orange || old.violet != violet || old.sky != sky || old.ring != ring || old.ink != ink || old.glow != glow;
}
