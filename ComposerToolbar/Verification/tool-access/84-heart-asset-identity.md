# Tapback heart asset identity

Native tapback picker hierarchy (06) shows the heart cell uses:
- Image identifier heart_072 at {{21.2,172.8},{44.0,44.0}},
- Cell identifier heart, label Heart, hitPoint {43.0,194.9}.

Catalog extraction:
- heart_072, heart_073, heart_108 are all 44x44 pt / 132 px @3x pink hearts.
- Average opaque pink RGB: heart_072=(239.7,145.2,189.3), heart_108=(239.8,145.4,189.5).
- Native applied heart average in reference 07 is (249.3,159.5,212.5) at 1x screenshot resolution.

The bundled TapbackHeart.imageset uses heart_108; it is visually the same pink asset family used by the picker. Source images preserved in 76-hearts/.
