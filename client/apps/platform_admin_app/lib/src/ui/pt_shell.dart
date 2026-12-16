import 'dart:ui';

import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/components/platform_brand_icon.dart';
import 'package:platform_admin_app/src/components/platform_nav.dart';
import 'package:platform_admin_app/src/components/platform_shell_sheets.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_palette.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:platform_admin_app/src/ui/pt_tokens.dart';

export 'package:platform_admin_app/src/components/platform_shell.dart';

/// Adaptive Control Room shell for Platform Admin.
///
/// - `>= 1024`: persistent left navigation rail (`240` px at `1024..1439`,
///   `264` px at `>= 1440`) + `64` px top strip + `1440` max-width content
///   column with NO horizontal padding (pages own their gutters).
/// - `< 1024`: `56` px identity strip + frosted `68` px floating bottom dock
///   (`24` px radius, [PtPalette.lift2]).
class PtShell extends ConsumerWidget {
  const PtShell({
    super.key,
    required this.currentRoute,
    required this.child,
    this.onNavigate,
    this.contextBar,
    this.showStrip = true,
    this.floatingAction,
  });

  final String currentRoute;
  final Widget child;
  final ValueChanged<String>? onNavigate;
  final Widget? contextBar;
  final bool showStrip;
  final Widget? floatingAction;

  void _navigate(BuildContext context, String route) {
    if (onNavigate != null) {
      onNavigate!(route);
      return;
    }
    try {
      context.go(route);
    } catch (_) {}
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final strings = ref.read(uiStringsProvider);
    final confirmed = await showPtModal<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PtSheet(
        key: const Key('shell-signout-sheet'),
        title: strings(CommonKeys.buttonSignOut),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              strings(PlatformAdminKeys.headerAccount),
              style: ctx.ptType.body,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  key: const Key('shell-signout-cancel'),
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(ctx).pop(false),
                ),
                const SizedBox(width: 12),
                PtButton(
                  key: const Key('shell-signout-confirm'),
                  label: strings(CommonKeys.buttonSignOut),
                  variant: PtButtonVariant.danger,
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).signOut();
      if (context.mounted) {
        _navigate(context, '/signin');
      }
    }
  }

  String _sectionLabel(UiStrings strings, List<PlatformNavEntry> entries) {
    if (currentRoute == '/audit-log') {
      return strings(PlatformAdminKeys.pageAuditTitle);
    }
    if (currentRoute.startsWith('/profile')) {
      return strings(PlatformAdminKeys.pageProfileTitle);
    }
    for (final entry in entries) {
      if (entry.isActive(currentRoute)) {
        return strings(entry.labelKey);
      }
    }
    return strings(PlatformAdminKeys.headerTitle);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= PtBreakpoints.tablet;
    final strings = ref.watch(uiStringsProvider);
    final navItems = PlatformNavData.visibleItems(
      ref.watch(platformSubRoleProvider),
    );

    if (useRail) {
      final railWidth = width >= PtBreakpoints.wide ? 264.0 : 240.0;
      return Scaffold(
        backgroundColor: PtPalette.canvas,
        body: SafeArea(
          child: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: SizedBox(
                    key: const Key('pt-shell-rail'),
                    width: railWidth,
                    child: _ControlRail(
                      currentRoute: currentRoute,
                      onNavigate: (r) => _navigate(context, r),
                      onSignOut: () => _confirmSignOut(context, ref),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showStrip)
                        FocusTraversalOrder(
                          order: const NumericFocusOrder(2),
                          child: _DesktopTopStrip(
                            sectionLabel: _sectionLabel(strings, navItems),
                            contextBar: contextBar,
                            onNavigate: (r) => _navigate(context, r),
                            onSignOut: () => _confirmSignOut(context, ref),
                          ),
                        )
                      else if (contextBar != null)
                        ?contextBar,
                      Expanded(
                        child: FocusTraversalOrder(
                          order: const NumericFocusOrder(3),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              key: const Key('pt-shell-content-box'),
                              constraints: const BoxConstraints(
                                maxWidth: PtLayout.maxContent,
                              ),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: PtPalette.canvas,
      body: SafeArea(
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showStrip)
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(1),
                      child: _CompactTopStrip(
                        sectionLabel: _sectionLabel(strings, navItems),
                        onNavigate: (r) => _navigate(context, r),
                        onSignOut: () => _confirmSignOut(context, ref),
                      ),
                    ),
                  ?contextBar,
                  Expanded(
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(2),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 84),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            key: const Key('pt-shell-content-box'),
                            constraints: const BoxConstraints(
                              maxWidth: PtLayout.maxContent,
                            ),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (floatingAction != null)
                Positioned.directional(
                  textDirection: Directionality.of(context),
                  end: 16,
                  bottom: 100,
                  child: FocusTraversalOrder(
                    order: const NumericFocusOrder(2.5),
                    child: floatingAction!,
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(3),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: _FrostedDock(
                        key: const Key('pt-shell-dock'),
                        currentRoute: currentRoute,
                        onNavigate: (r) => _navigate(context, r),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Page frame inside the router-level shell (M1-07).
///
/// Owns what used to belong to [PtShell.floatingAction]: the pill renders
/// only at compact widths (the rail layout never showed it) at the exact
/// former place, end 16 and 16 above the dock reserve, so the hoist is
/// pixel-neutral. The shell's content area already reserves the dock
/// height, which is why the offset is 16 here and was 100 on the screen.
class PtPageFrame extends StatelessWidget {
  const PtPageFrame({
    super.key,
    required this.child,
    this.contextBar,
    this.floatingAction,
  });

  final Widget child;
  final Widget? contextBar;
  final Widget? floatingAction;

  @override
  Widget build(BuildContext context) {
    final fab = floatingAction;
    final showFab =
        fab != null && MediaQuery.sizeOf(context).width < PtBreakpoints.tablet;
    Widget body = child;
    if (showFab) {
      body = Stack(
        children: [
          Positioned.fill(child: child),
          Positioned.directional(
            textDirection: Directionality.of(context),
            end: 16,
            bottom: 16,
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(2.5),
              child: fab,
            ),
          ),
        ],
      );
    }
    final bar = contextBar;
    if (bar == null) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        bar,
        Expanded(child: body),
      ],
    );
  }
}

class _ControlRail extends ConsumerWidget {
  const _ControlRail({
    required this.currentRoute,
    required this.onNavigate,
    required this.onSignOut,
  });

  final String currentRoute;
  final ValueChanged<String> onNavigate;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final session = ref.watch(authControllerProvider).value;
    final name = session?.user.displayName.trim() ?? '';
    final email = session?.user.email.trim() ?? '';
    final initials = platformInitials(name);
    final roleLabel = platformRoleLabel(strings, session, compact: true);
    final navItems = PlatformNavData.visibleItems(
      ref.watch(platformSubRoleProvider),
    );

    return Container(
      decoration: const BoxDecoration(
        color: PtPalette.rail,
        border: BorderDirectional(end: BorderSide(color: PtPalette.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 8, 20),
            child: Row(
              children: [
                const _PtBrandMark(size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'TrueReport',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.cardTitle.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Semantics(
              container: true,
              label: strings(PlatformAdminKeys.headerTitle),
              child: ListView(
                children: [
                  for (final entry in navItems) ...[
                    _RailItem(
                      entry: entry,
                      label: strings(entry.labelKey),
                      selected: entry.isActive(currentRoute),
                      onTap: () => onNavigate(entry.route),
                    ),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 24, thickness: 1, color: PtPalette.border),
          Container(
            padding: const EdgeInsetsDirectional.all(12),
            decoration: BoxDecoration(
              color: PtPalette.card,
              border: Border.all(color: PtPalette.border),
              borderRadius: BorderRadius.circular(PtShape.control),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: PtPalette.accentSoft,
                        shape: BoxShape.circle,
                      ),
                      child: initials.isEmpty
                          ? const Icon(
                              Icons.person_rounded,
                              size: 16,
                              color: PtPalette.accent,
                            )
                          : Text(
                              initials,
                              style: type.micro.copyWith(
                                color: PtPalette.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name.isEmpty ? roleLabel : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.meta.copyWith(
                              color: PtPalette.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (email.isNotEmpty)
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.micro,
                            ),
                          Text(
                            roleLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.micro.copyWith(color: PtPalette.accent),
                          ),
                        ],
                      ),
                    ),
                    _AccountPopupMenu(
                      menuKey: const Key('rail-account-menu'),
                      onNavigate: onNavigate,
                      onSignOut: onSignOut,
                      child: const SizedBox(
                        width: 36,
                        height: 44,
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 18,
                          color: PtPalette.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const _LanguageSelector(
                  buttonKey: Key('rail-language-toggle'),
                  expanded: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.entry,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final PlatformNavEntry entry;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: Focus(
        onFocusChange: (v) => setState(() => _focused = v),
        child: Material(
          color: widget.selected ? PtPalette.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(PtShape.control),
          child: InkWell(
            key: Key('nav-${widget.entry.id}'),
            borderRadius: BorderRadius.circular(PtShape.control),
            onTap: widget.onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PtShape.control),
                border: _focused
                    ? Border.all(color: PtPalette.focus, width: 2)
                    : null,
              ),
              child: Row(
                children: [
                  Icon(
                    widget.entry.icon,
                    size: 20,
                    color: widget.selected ? PtPalette.accent : PtPalette.muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.body.copyWith(
                        color: widget.selected
                            ? PtPalette.ink
                            : PtPalette.muted,
                        fontWeight: widget.selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopTopStrip extends ConsumerWidget {
  const _DesktopTopStrip({
    required this.sectionLabel,
    required this.onNavigate,
    required this.onSignOut,
    this.contextBar,
  });

  final String sectionLabel;
  final ValueChanged<String> onNavigate;
  final VoidCallback onSignOut;
  final Widget? contextBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final strings = ref.watch(uiStringsProvider);
    final session = ref.watch(authControllerProvider).value;
    final initials = platformInitials(session?.user.displayName ?? '');

    return Container(
      decoration: const BoxDecoration(
        color: PtPalette.card,
        border: Border(bottom: BorderSide(color: PtPalette.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      sectionLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.cardTitle,
                    ),
                  ),
                  const _LanguageSelector(
                    buttonKey: Key('btn-header-language-selector'),
                  ),
                  const SizedBox(width: 8),
                  PtIconButton(
                    key: const Key('btn-header-notifications'),
                    icon: Icons.notifications_none_rounded,
                    semanticLabel: strings(
                      PlatformAdminKeys.headerNotifications,
                    ),
                    onPressed: () => showPlatformNotificationsSheet(context),
                  ),
                  PtIconButton(
                    key: const Key('btn-header-help'),
                    icon: Icons.help_outline_rounded,
                    semanticLabel: strings(PlatformAdminKeys.headerHelp),
                    onPressed: () => showPlatformHelpSheet(context),
                  ),
                  const SizedBox(width: 4),
                  _AccountPopupMenu(
                    menuKey: const Key('btn-header-user-menu'),
                    onNavigate: onNavigate,
                    onSignOut: onSignOut,
                    child: _AvatarBadge(initials: initials),
                  ),
                ],
              ),
            ),
          ),
          ?contextBar,
        ],
      ),
    );
  }
}

class _CompactTopStrip extends ConsumerWidget {
  const _CompactTopStrip({
    required this.sectionLabel,
    required this.onNavigate,
    required this.onSignOut,
  });

  final String sectionLabel;
  final ValueChanged<String> onNavigate;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final session = ref.watch(authControllerProvider).value;
    final initials = platformInitials(session?.user.displayName ?? '');

    return Container(
      height: 56,
      decoration: const BoxDecoration(
        color: PtPalette.card,
        border: Border(bottom: BorderSide(color: PtPalette.border)),
      ),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
      child: Row(
        children: [
          const _PtBrandMark(size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              sectionLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: type.cardTitle,
            ),
          ),
          const _LanguageSelector(
            buttonKey: Key('btn-header-language-selector'),
          ),
          const SizedBox(width: 6),
          _AccountPopupMenu(
            menuKey: const Key('btn-header-user-menu'),
            onNavigate: onNavigate,
            onSignOut: onSignOut,
            child: _AvatarBadge(initials: initials),
          ),
        ],
      ),
    );
  }
}

class _AvatarBadge extends StatelessWidget {
  const _AvatarBadge({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return SizedBox(
      width: 44,
      height: 44,
      child: Center(
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: PtPalette.accent,
            shape: BoxShape.circle,
          ),
          child: initials.isEmpty
              ? const Icon(
                  Icons.person_rounded,
                  size: 16,
                  color: PtPalette.onAccent,
                )
              : Text(
                  initials,
                  style: type.micro.copyWith(
                    color: PtPalette.onAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}

class _AccountPopupMenu extends ConsumerWidget {
  const _AccountPopupMenu({
    required this.menuKey,
    required this.onNavigate,
    required this.onSignOut,
    required this.child,
  });

  final Key menuKey;
  final ValueChanged<String> onNavigate;
  final VoidCallback onSignOut;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;

    return Semantics(
      button: true,
      label: strings(PlatformAdminKeys.headerAccount),
      child: PopupMenuButton<String>(
        key: menuKey,
        tooltip: strings(PlatformAdminKeys.headerAccount),
        offset: const Offset(0, 44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PtShape.card),
          side: const BorderSide(color: PtPalette.border),
        ),
        itemBuilder: (_) => [
          PopupMenuItem<String>(
            key: const Key('account-menu-profile'),
            value: 'profile',
            child: Text(
              strings(PlatformAdminKeys.pageProfileTitle),
              style: type.body,
            ),
          ),
          PopupMenuItem<String>(
            key: const Key('account-menu-audit'),
            value: 'audit',
            child: Text(
              strings(PlatformAdminKeys.pageAuditTitle),
              style: type.body,
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            key: const Key('account-menu-signout'),
            value: 'signout',
            child: Text(
              strings(CommonKeys.buttonSignOut),
              style: type.body.copyWith(
                color: PtPalette.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        onSelected: (value) {
          switch (value) {
            case 'profile':
              onNavigate('/profile');
            case 'audit':
              onNavigate('/audit-log');
            case 'signout':
              onSignOut();
          }
        },
        child: child,
      ),
    );
  }
}

class _LanguageSelector extends ConsumerWidget {
  const _LanguageSelector({required this.buttonKey, this.expanded = false});

  final Key buttonKey;
  final bool expanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    // L4-01: organisation subset only; falls back to every bundled language.
    final scope = ref.watch(bundledLanguageScopeProvider);
    final languages = bundledLanguagesFor(scope.allowedCodes);
    final active = bundledEffectiveCode(
      ref.watch(platformBundledLocaleProvider),
      allowedCodes: scope.allowedCodes,
      defaultCode: scope.defaultCode,
    ).toUpperCase();

    final pill = Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: PtPalette.sunken,
        borderRadius: BorderRadius.circular(PtShape.pill),
        border: Border.all(color: PtPalette.border),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.translate_rounded, size: 15, color: PtPalette.muted),
          const SizedBox(width: 6),
          Text(
            active,
            style: type.micro.copyWith(
              color: PtPalette.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    if (languages.length <= 1) {
      return Semantics(
        label: strings(PlatformAdminKeys.headerLanguage),
        child: pill,
      );
    }

    return PopupMenuButton<String>(
      key: buttonKey,
      tooltip: strings(PlatformAdminKeys.headerLanguage),
      offset: const Offset(0, 44),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PtShape.card),
        side: const BorderSide(color: PtPalette.border),
      ),
      itemBuilder: (_) => [
        for (final lang in languages)
          PopupMenuItem<String>(
            value: lang.code,
            child: Text(
              lang.nativeName.isNotEmpty ? lang.nativeName : lang.code,
              style: type.body,
            ),
          ),
      ],
      onSelected: (code) async {
        await ref
            .read(platformBundledLocaleProvider.notifier)
            .setLanguage(code);
      },
      child: pill,
    );
  }
}

class _FrostedDock extends ConsumerWidget {
  const _FrostedDock({
    required this.currentRoute,
    required this.onNavigate,
    super.key,
  });

  final String currentRoute;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final items = PlatformNavData.visibleItems(
      ref.watch(platformSubRoleProvider),
    );

    return Semantics(
      container: true,
      label: strings(PlatformAdminKeys.headerTitle),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PtShape.large),
            boxShadow: PtPalette.lift2,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PtShape.large),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                height: 68,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: PtPalette.card.withValues(alpha: 0.92),
                  border: Border.all(color: PtPalette.border),
                  borderRadius: BorderRadius.circular(PtShape.large),
                ),
                child: Row(
                  children: [
                    for (final entry in items)
                      Expanded(
                        flex: entry.isActive(currentRoute) ? 3 : 1,
                        child: _DockItem(
                          entry: entry,
                          label: strings(entry.labelKey),
                          selected: entry.isActive(currentRoute),
                          onTap: () => onNavigate(entry.route),
                          textStyle: type.micro,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatefulWidget {
  const _DockItem({
    required this.entry,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.textStyle,
  });

  final PlatformNavEntry entry;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final TextStyle textStyle;

  @override
  State<_DockItem> createState() => _DockItemState();
}

class _DockItemState extends State<_DockItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: Focus(
        onFocusChange: (v) => setState(() => _focused = v),
        child: Material(
          color: widget.selected ? PtPalette.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(PtShape.pill),
          child: InkWell(
            key: Key('nav-${widget.entry.id}'),
            borderRadius: BorderRadius.circular(PtShape.pill),
            onTap: widget.onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PtShape.pill),
                border: _focused
                    ? Border.all(color: PtPalette.focus, width: 2)
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    widget.entry.icon,
                    size: 20,
                    color: widget.selected ? PtPalette.accent : PtPalette.muted,
                  ),
                  if (widget.selected) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: widget.textStyle.copyWith(
                          color: PtPalette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PtBrandMark extends StatelessWidget {
  const _PtBrandMark({this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'TrueReport',
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: PtPalette.accent,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: SvgPicture.string(
            platformBrandIconSvg,
            width: size * 0.5,
            height: size * 0.5,
            colorFilter: const ColorFilter.mode(
              PtPalette.onAccent,
              BlendMode.srcIn,
            ),
          ),
        ),
      ),
    );
  }
}
