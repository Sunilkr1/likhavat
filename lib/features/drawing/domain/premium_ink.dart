import 'dart:ui';

/// Inks that shimmer. A stroke only stores the base colour, so notes stay
/// readable by code that knows nothing about the shimmer.
enum PremiumInk {
  gold('Gold', 0xFFD4A017, 0xFF8F6508, 0xFFFFE9A0),
  silver('Silver', 0xFF9EA5AE, 0xFF626A74, 0xFFF1F4F7),
  roseGold('Rose gold', 0xFFC98276, 0xFF8E4A42, 0xFFFBD5CB),
  copper('Copper', 0xFFB8672E, 0xFF75380F, 0xFFF3B283),
  emerald('Emerald', 0xFF0E8F62, 0xFF04543A, 0xFF62E0AE),
  sapphire('Sapphire', 0xFF1F55C9, 0xFF0D2C78, 0xFF83B0FF),
  ruby('Ruby', 0xFFB8123F, 0xFF6C0521, 0xFFFF7C9C),
  amethyst('Amethyst', 0xFF8339C2, 0xFF4B1878, 0xFFD5A2FF);

  const PremiumInk(this.label, this.base, this.shade, this.shine);
  final String label;
  final int base;
  final int shade;
  final int shine;

  /// The ink stored as [color], whatever its transparency.
  static PremiumInk? of(int color) => _byRgb[color & 0xFFFFFF];
  static final _byRgb = {for (final ink in values) ink.base & 0xFFFFFF: ink};

  /// Direction and length of one sweep from shade to shine, on the page.
  static const _sweep = Offset(64, 40);

  List<Color> get colors => [Color(shade), Color(base), Color(shine)];

  Shader get shader => _shaders[this] ??= Gradient.linear(
    Offset.zero,
    _sweep,
    colors,
    const [0, _middle, 1],
    TileMode.mirror,
  );
  static final _shaders = <PremiumInk, Shader>{};
  static const _middle = 0.55;

  /// Colour of the shimmer at [point], for formats without gradients.
  Color colorAt(Offset point) {
    final along =
        (point.dx * _sweep.dx + point.dy * _sweep.dy) / _sweep.distanceSquared;
    final phase = along.abs() % 2;
    final t = phase > 1 ? 2 - phase : phase;
    return t < _middle
        ? Color.lerp(Color(shade), Color(base), t / _middle)!
        : Color.lerp(Color(base), Color(shine), (t - _middle) / (1 - _middle))!;
  }
}
