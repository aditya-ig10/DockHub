import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/app_type.dart';
import '../../widgets/neo_button.dart';

class ComingSoonScreen extends StatelessWidget {
  final AppType type;

  const ComingSoonScreen({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.string(
                  _constructionIconSvg,
                  width: 120,
                  height: 120,
                ),
                const SizedBox(height: 16),
                Container(
                  color: accent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Text(
                    'COMING SOON.',
                    style: GoogleFonts.bebasNeue(
                      fontSize: 64,
                      letterSpacing: 2,
                      color: Colors.black,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Full ${type.label} editor is on the way.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.spaceMono(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 180,
                  child: NeoButton(
                    label: 'BACK',
                    fullWidth: true,
                    onPressed: () => context.pop(),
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

const _constructionIconSvg = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
  <rect x="20" y="14" width="80" height="18" fill="#111111" stroke="#000000" stroke-width="2"/>
  <rect x="20" y="14" width="10" height="18" fill="#FFE500"/>
  <rect x="40" y="14" width="10" height="18" fill="#FFE500"/>
  <rect x="60" y="14" width="10" height="18" fill="#FFE500"/>
  <rect x="80" y="14" width="10" height="18" fill="#FFE500"/>

  <rect x="34" y="36" width="52" height="18" fill="#FFE500" stroke="#000000" stroke-width="3"/>
  <rect x="42" y="42" width="8" height="8" fill="#111111"/>
  <rect x="56" y="42" width="8" height="8" fill="#111111"/>
  <rect x="70" y="42" width="8" height="8" fill="#111111"/>

  <rect x="20" y="60" width="80" height="16" fill="#111111" stroke="#000000" stroke-width="2"/>
  <rect x="20" y="60" width="12" height="16" fill="#FFE500"/>
  <rect x="44" y="60" width="12" height="16" fill="#FFE500"/>
  <rect x="68" y="60" width="12" height="16" fill="#FFE500"/>
  <rect x="92" y="60" width="8" height="16" fill="#FFE500"/>

  <rect x="12" y="84" width="96" height="24" fill="#FFFFFF" stroke="#000000" stroke-width="3"/>
  <line x1="18" y1="90" x2="102" y2="90" stroke="#000000" stroke-width="2"/>
  <line x1="18" y1="96" x2="102" y2="96" stroke="#000000" stroke-width="2"/>
  <line x1="18" y1="102" x2="102" y2="102" stroke="#000000" stroke-width="2"/>
</svg>
''';
