import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/app_type.dart';
import '../../widgets/neo_button.dart';
import '../../widgets/neo_card.dart';

class _Template {
  final String name;
  final String category;
  final String? docsTemplateKey;
  const _Template(this.name, this.category, {this.docsTemplateKey});
}

const _docsTemplates = [
  _Template('Blank', 'START', docsTemplateKey: 'BLANK'),
  _Template('Meeting Notes', 'WORK', docsTemplateKey: 'MEETING NOTES'),
  _Template('Project Brief', 'WORK', docsTemplateKey: 'PROJECT BRIEF'),
  _Template('Resume', 'PERSONAL', docsTemplateKey: 'RESUME'),
  _Template('Letter', 'PERSONAL', docsTemplateKey: 'LETTER'),
];

const _defaultTemplates = [
  _Template('Blank', 'START'),
  _Template('Budget', 'FINANCE'),
  _Template('Proposal', 'BUSINESS'),
  _Template('Invoice', 'FINANCE'),
  _Template('Pitch Deck', 'BUSINESS'),
  _Template('Report', 'BUSINESS'),
];

class TemplatePickerScreen extends StatelessWidget {
  final AppType type;
  const TemplatePickerScreen({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final type = this.type;
    final fg = Theme.of(context).colorScheme.onSurface;
    final templates = type == AppType.docs ? _docsTemplates : _defaultTemplates;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: Text(
                'TEMPLATES',
                style: GoogleFonts.bebasNeue(
                  fontSize: 48,
                  letterSpacing: 3,
                  color: fg,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'PICK A STARTING POINT — ${type.label}',
                style: GoogleFonts.spaceMono(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                  color: fg.withValues(alpha: 0.7),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.78,
                ),
                itemCount: templates.length,
                itemBuilder: (_, i) {
                  final t = templates[i];
                  return _TemplateCard(
                    template: t,
                    type: type,
                    onUse: () {
                      context.pop();
                      final fileId =
                          'new_${DateTime.now().millisecondsSinceEpoch}';
                      final templateKey = Uri.encodeComponent(
                        t.docsTemplateKey ?? 'BLANK',
                      );
                      final encodedName = Uri.encodeQueryComponent(
                        t.name.toUpperCase(),
                      );
                      final templateQuery = type == AppType.docs
                          ? '&template=$templateKey'
                          : '';
                      context.push(
                        '/editor/${type.name}/$fileId?name=$encodedName&mode=edit$templateQuery',
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final _Template template;
  final AppType type;
  final VoidCallback onUse;

  const _TemplateCard({
    required this.template,
    required this.type,
    required this.onUse,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return NeoCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              color: type.accent.withValues(alpha: 0.2),
              alignment: Alignment.center,
              child: Icon(type.icon, size: 46, color: type.accent),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondary,
                    border: Border.all(color: fg, width: 1.5),
                  ),
                  child: Text(
                    template.category,
                    style: GoogleFonts.spaceMono(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: Colors.black,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  template.name.toUpperCase(),
                  style: GoogleFonts.bebasNeue(
                    fontSize: 18,
                    letterSpacing: 1.5,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 6),
                NeoButton(
                  label: 'USE',
                  fullWidth: true,
                  shadowOffset: 2,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  onPressed: onUse,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
