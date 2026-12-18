import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// One labelled step of the signup rail.
class SignupStep {
  const SignupStep({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

/// The signup surface: an accent identity panel beside the form card.
///
/// Desktop (>= 900 px) is a two-column split; phone stacks a compact identity
/// band above the card so the form stays the focus. RTL is inherited - every
/// inset is directional and the step rail mirrors with the text.
class SignupWizardFrame extends ConsumerWidget {
  const SignupWizardFrame({
    required this.step,
    required this.steps,
    required this.title,
    this.subtitle,
    required this.child,
    this.onBack,
    this.backLabel,
    super.key,
  });

  /// Zero-based index of the active step.
  final int step;
  final List<SignupStep> steps;
  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onBack;
  final String? backLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final brandName =
        ref.watch(surfaceBrandProvider)?.brandName ?? platformBrandName;
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 900;
    final gutter = width < WsBreakpoints.phone ? 16.0 : 32.0;

    final hero = _HeroPanel(
      step: step,
      steps: steps,
      brandName: brandName,
      portalLabel: t(WorkshopAdminKeys.signInPortalLabel),
      headline: t(WorkshopAdminKeys.signInBrandLine),
      compact: !desktop,
    );
    final card = _FormCard(
      step: step,
      total: steps.length,
      title: title,
      subtitle: subtitle,
      onBack: onBack,
      backLabel: backLabel,
      child: child,
    );

    return Scaffold(
      backgroundColor: WsPalette.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: gutter,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: desktop
                  ? IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 5, child: hero),
                          const SizedBox(width: 24),
                          Expanded(flex: 4, child: card),
                        ],
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [hero, const SizedBox(height: 16), card],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({
    required this.step,
    required this.steps,
    required this.brandName,
    required this.portalLabel,
    required this.headline,
    required this.compact,
  });

  final int step;
  final List<SignupStep> steps;
  final String brandName;
  final String portalLabel;
  final String headline;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final t = UiStrings.of(context);
    final progressLabel = t(WorkshopAdminKeys.stepCounter, {
      'current': step + 1,
      'total': steps.length,
    });

    final brand = Row(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: WsPalette.onAccent,
            borderRadius: BorderRadius.circular(WsShape.control),
          ),
          child: Text(
            'TR',
            style: type.meta.copyWith(
              color: WsPalette.accent,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                brandName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type.cardTitle.copyWith(
                  color: WsPalette.onAccent,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                portalLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type.meta.copyWith(
                  color: WsPalette.onAccent.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final rail = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          _RailStep(
            index: i,
            label: steps[i].label,
            icon: steps[i].icon,
            active: i == step,
            done: i < step,
          ),
          if (i < steps.length - 1) const SizedBox(height: 10),
        ],
      ],
    );

    final spine = WorkshopTickSpine(
      done: step + 1,
      total: steps.length,
      fillColor: WsPalette.onAccent,
      trackColor: WsPalette.onAccent.withValues(alpha: 0.24),
      semanticLabel: progressLabel,
      tickWidth: 22,
      tickHeight: 6,
      gap: 6,
    );

    return Container(
      padding: EdgeInsetsDirectional.all(compact ? 20 : 36),
      decoration: BoxDecoration(
        gradient: WsPalette.heroGradient,
        borderRadius: BorderRadius.circular(WsShape.large),
      ),
      child: DefaultTextStyle.merge(
        style: type.body.copyWith(color: WsPalette.onAccent),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            brand,
            SizedBox(height: compact ? 20 : 40),
            if (!compact) ...[
              Text(
                headline,
                style: type.page.copyWith(color: WsPalette.onAccent),
              ),
              const SizedBox(height: 24),
            ],
            rail,
            SizedBox(height: compact ? 16 : 28),
            spine,
            if (!compact) ...[
              const Spacer(),
              const SizedBox(height: 32),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: WorkshopChassisMark(
                  color: WsPalette.onAccent.withValues(alpha: 0.28),
                  width: 260,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RailStep extends StatelessWidget {
  const _RailStep({
    required this.index,
    required this.label,
    required this.icon,
    required this.active,
    required this.done,
  });

  final int index;
  final String label;
  final IconData icon;
  final bool active;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final foreground = active || done
        ? WsPalette.onAccent
        : WsPalette.onAccent.withValues(alpha: 0.62);
    return Semantics(
      selected: active,
      label: label,
      child: ExcludeSemantics(
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? WsPalette.onAccent
                    : WsPalette.onAccent.withValues(alpha: done ? 0.22 : 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                done ? Icons.check : icon,
                size: 15,
                color: active ? WsPalette.accent : foreground,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type.meta.copyWith(
                  color: foreground,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.step,
    required this.total,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onBack,
    this.backLabel,
  });

  final int step;
  final int total;
  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onBack;
  final String? backLabel;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final t = UiStrings.of(context);
    final isPhone = context.isPhone;
    return WsSurface(
      padding: EdgeInsetsDirectional.all(isPhone ? 20 : 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onBack != null) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('signup-back'),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back, size: 16),
                label: Text(backLabel ?? ''),
                style: TextButton.styleFrom(
                  foregroundColor: WsPalette.muted,
                  padding: EdgeInsetsDirectional.zero,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            t(WorkshopAdminKeys.stepCounter, {
              'current': step + 1,
              'total': total,
            }),
            style: type.micro.copyWith(
              color: WsPalette.accent,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(title, style: type.section.copyWith(color: WsPalette.ink)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, style: type.body.copyWith(color: WsPalette.muted)),
          ],
          const SizedBox(height: 24),
          child,
        ],
      ),
    );
  }
}
