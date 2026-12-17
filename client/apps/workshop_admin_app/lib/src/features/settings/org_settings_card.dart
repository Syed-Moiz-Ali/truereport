import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';

/// Organisation-level settings summary (M4-06): the active organisation's
/// effective brand profile as read from the M4-03/M4-02 cache.
///
/// Read-only by design in this card: the brand write form (PUT/logo upload)
/// is not offered here, so an organisation section can never issue a write
/// for a role the server would reject (AREA_MANAGER is read-only per §F).
class OrgSettingsCard extends ConsumerWidget {
  const OrgSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final brand = ref.watch(orgBrandProvider);
    if (brand == null) {
      // Nothing fetched or cached yet: an empty card would imply data.
      return const SizedBox.shrink();
    }
    final supportEmail = brand.supportEmail;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 12),
      child: WsSurface(
        key: const Key('settings-org-brand'),
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WsRowTile(
              key: const Key('settings-org-brand-name'),
              leadingIcon: Icons.palette_outlined,
              title: Text(brand.brandName),
              trailing: _BrandSwatches(
                primary: brand.primary,
                accent: brand.accent,
              ),
            ),
            if (supportEmail != null)
              WsRowTile(
                key: const Key('settings-org-support-email'),
                showDivider: true,
                leadingIcon: Icons.mail_outline,
                title: Text(t(WorkshopAdminKeys.channelEmail)),
                subtitle: Text(wsLtr(supportEmail)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Primary/accent dots with their hex value as the accessible label.
class _BrandSwatches extends StatelessWidget {
  const _BrandSwatches({required this.primary, required this.accent});

  final Color? primary;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final colors = <Color?>[primary, accent].whereType<Color>().toList();
    if (colors.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < colors.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Semantics(
            label: hexOf(colors[i]),
            child: ExcludeSemantics(
              child: Container(
                key: Key('settings-org-swatch-$i'),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: colors[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: WsPalette.border),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
