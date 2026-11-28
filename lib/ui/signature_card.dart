import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/models.dart';
import 'widgets.dart';

/// Carte « Signature » : état signé/non signé, alias (CN), organisation, ville, dates d'expiration,
/// schémas v1/v2/v3 et empreintes.
class SignatureCard extends StatelessWidget {
  final bool signed;
  final CertInfo? cert;
  final List<String> schemes;
  const SignatureCard({super.key, required this.signed, required this.cert, required this.schemes});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final c = cert;

    final Color stateColor;
    final String stateText;
    String? expiryText;
    if (!signed || c == null) {
      stateColor = Colors.redAccent;
      stateText = s.tr('unsigned');
    } else if (c.expired) {
      stateColor = Colors.redAccent;
      stateText = s.tr('sig_expired');
    } else if (c.notYetValid) {
      stateColor = Colors.orange;
      stateText = s.tr('sig_not_yet');
    } else {
      stateColor = Colors.green;
      stateText = s.tr('sig_valid');
    }
    if (c != null) {
      final days = DateTime.fromMillisecondsSinceEpoch(c.notAfter).difference(DateTime.now()).inDays;
      expiryText = days >= 0
          ? s.tr('expires_in', {'n': '$days'})
          : s.tr('expired_ago', {'n': '${-days}'});
    }

    final rows = <(String, String)>[
      if (c != null) ...[
        (s.tr('alias_cn'), c.alias),
        (s.tr('organization'), c.organization),
        (s.tr('org_unit'), c.unit),
        (s.tr('city'), c.city),
        (s.tr('region'), c.state),
        (s.tr('country'), c.country),
        (s.tr('valid_from'), formatDate(c.notBefore)),
        (s.tr('valid_to'), '${formatDate(c.notAfter)}${expiryText == null ? '' : '\n$expiryText'}'),
        (s.tr('issuer'), c.selfSigned ? s.tr('self_signed') : c.issuer.entries.map((e) => '${e.key}=${e.value}').join(', ')),
        (s.tr('algorithm'), c.algorithm),
        (s.tr('serial'), c.serial),
        ('SHA-256', c.sha256),
        ('SHA-1', c.sha1),
        ('MD5', c.md5),
      ],
    ].where((r) => r.$2.trim().isNotEmpty).toList();

    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(signed ? Icons.verified_rounded : Icons.gpp_bad_rounded, color: stateColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(s.tr('signature'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          Pill(signed ? s.tr('signed') : s.tr('unsigned'), color: stateColor),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Pill(stateText, color: stateColor),
          for (final sc in schemes) Pill(sc, icon: Icons.shield_rounded, color: cs.secondary),
        ]),
        const SizedBox(height: 8),
        for (final r in rows)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Clipboard.setData(ClipboardData(text: r.$2));
              showSnack(context, s.tr('copied'));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.$1, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: cs.primary)),
                const SizedBox(height: 2),
                Text(r.$2, style: const TextStyle(fontSize: 13.5)),
              ]),
            ),
          ),
        if (c != null) ...[
          const SizedBox(height: 6),
          Text(s.tr('alias_note'), style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
        ],
      ]),
    );
  }
}
