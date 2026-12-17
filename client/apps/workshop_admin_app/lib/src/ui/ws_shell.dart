import 'dart:ui';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// One top-level destination in [WsShell].
@immutable
class WsShellDestination {
  const WsShellDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.key,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Key key;
}

/// Responsive Workshop Admin shell ("The Bench").
///
/// - `>= 1024`: left identity rail (264 px at 1024-1439, 288 px at >= 1440) +
///   transparent 64 px top strip + 1280 max-width content column.
/// - `< 1024`: 56 px identity strip + frosted 68 px floating bottom dock.
class WsShell extends StatelessWidget {
  const WsShell({
    required this.workshopName,
    required this.selectedIndex,
    required this.onSelected,
    required this.destinations,
    required this.accountInitials,
    required this.accountName,
    required this.accountEmail,
    required this.onSettings,
    required this.onSignOut,
    required this.onToggleLanguage,
    required this.languageLabel,
    required this.settingsLabel,
    required this.signOutLabel,
    required this.navigationLabel,
    required this.child,
    this.searchLabel = '',
    this.notificationsAction,
    this.identitySwitcher,
    this.brandName = platformBrandName,
    super.key,
  });

  final String workshopName;
  final int? selectedIndex;
  final ValueChanged<int> onSelected;
  final List<WsShellDestination> destinations;
  final String accountInitials;
  final String accountName;
  final String accountEmail;
  final VoidCallback onSettings;
  final VoidCallback onSignOut;
  final VoidCallback onToggleLanguage;
  final String languageLabel;
  final String settingsLabel;
  final String signOutLabel;
  final String navigationLabel;
  final String searchLabel;
  final Widget? notificationsAction;

  /// Management org/branch switcher (M1-06); null/empty for workshop admins.
  final Widget? identitySwitcher;

  /// Product wordmark: the runtime organisation brand when one applies,
  /// else the TrueReport platform default (unbranded = today's pixels).
  final String brandName;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= WsBreakpoints.tablet;

    if (useRail) {
      final railWidth = width >= WsBreakpoints.wide ? 288.0 : 264.0;
      return Scaffold(
        backgroundColor: WsPalette.page,
        body: SafeArea(
          child: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: SizedBox(
                    width: railWidth,
                    child: _IdentityRail(
                      workshopName: workshopName,
                      brandName: brandName,
                      destinations: destinations,
                      selectedIndex: selectedIndex,
                      onSelected: onSelected,
                      navigationLabel: navigationLabel,
                      accountInitials: accountInitials,
                      accountName: accountName,
                      accountEmail: accountEmail,
                      signOutLabel: signOutLabel,
                      onSignOut: onSignOut,
                      identitySwitcher: identitySwitcher,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FocusTraversalOrder(
                        order: const NumericFocusOrder(2),
                        child: _DesktopTopStrip(
                          searchLabel: searchLabel,
                          languageLabel: languageLabel,
                          onToggleLanguage: onToggleLanguage,
                          notificationsAction: notificationsAction,
                          accountInitials: accountInitials,
                          accountName: accountName,
                          accountEmail: accountEmail,
                          settingsLabel: settingsLabel,
                          signOutLabel: signOutLabel,
                          onSettings: onSettings,
                          onSignOut: onSignOut,
                        ),
                      ),
                      Expanded(
                        child: FocusTraversalOrder(
                          order: const NumericFocusOrder(3),
                          child: _ContentColumn(child: child),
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

    const dockReserve = 96.0;
    return Scaffold(
      backgroundColor: WsPalette.page,
      body: SafeArea(
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FocusTraversalOrder(
                    order: const NumericFocusOrder(1),
                    child: _MobileIdentityStrip(
                      workshopName: workshopName,
                      brandName: brandName,
                      notificationsAction: notificationsAction,
                      accountInitials: accountInitials,
                      accountName: accountName,
                      accountEmail: accountEmail,
                      languageLabel: languageLabel,
                      settingsLabel: settingsLabel,
                      signOutLabel: signOutLabel,
                      onToggleLanguage: onToggleLanguage,
                      onSettings: onSettings,
                      onSignOut: onSignOut,
                      identitySwitcher: identitySwitcher,
                    ),
                  ),
                  Expanded(
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(2),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: dockReserve),
                        child: _ContentColumn(child: child),
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(3),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: _FloatingDock(
                        destinations: destinations,
                        selectedIndex: selectedIndex,
                        onSelected: onSelected,
                        navigationLabel: navigationLabel,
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

class _ContentColumn extends StatelessWidget {
  const _ContentColumn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: wsMaxContent),
        child: child,
      ),
    );
  }
}

class _IdentityRail extends StatelessWidget {
  const _IdentityRail({
    required this.workshopName,
    required this.brandName,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.navigationLabel,
    required this.accountInitials,
    required this.accountName,
    required this.accountEmail,
    required this.signOutLabel,
    required this.onSignOut,
    this.identitySwitcher,
  });

  final String workshopName;
  final String brandName;
  final List<WsShellDestination> destinations;
  final int? selectedIndex;
  final ValueChanged<int> onSelected;
  final String navigationLabel;
  final String accountInitials;
  final String accountName;
  final String accountEmail;
  final String signOutLabel;
  final VoidCallback onSignOut;
  final Widget? identitySwitcher;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Semantics(
      container: true,
      label: navigationLabel,
      child: Container(
        decoration: const BoxDecoration(
          color: WsPalette.rail,
          border: BorderDirectional(end: BorderSide(color: WsPalette.border)),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 20, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  const _BrandMark(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          brandName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.cardTitle.copyWith(color: WsPalette.ink),
                        ),
                        Text(
                          workshopName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ?identitySwitcher,
            const SizedBox(height: 20),
            Expanded(
              child: ListView.separated(
                itemCount: destinations.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) => _RailItem(
                  destination: destinations[index],
                  selected: index == selectedIndex,
                  onTap: () => onSelected(index),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsetsDirectional.all(14),
              decoration: BoxDecoration(
                color: WsPalette.card,
                borderRadius: BorderRadius.circular(WsShape.control),
                border: Border.all(color: WsPalette.border),
                boxShadow: WsPalette.lift1,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _AvatarBadge(initials: accountInitials),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              accountName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.cardTitle.copyWith(
                                color: WsPalette.ink,
                              ),
                            ),
                            if (accountEmail.isNotEmpty)
                              Text(
                                accountEmail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.meta.copyWith(
                                  color: WsPalette.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  WsButton(
                    key: const Key('workshop-rail-signout'),
                    label: signOutLabel,
                    icon: Icons.logout,
                    onPressed: onSignOut,
                    variant: WsButtonVariant.tonal,
                    expand: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final WsShellDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final iconColor = widget.selected ? WsPalette.accent : WsPalette.muted;
    final labelColor = widget.selected ? WsPalette.ink : WsPalette.muted;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.destination.label,
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        child: Container(
          decoration: BoxDecoration(
            color: widget.selected ? WsPalette.card : Colors.transparent,
            borderRadius: BorderRadius.circular(WsShape.control),
            boxShadow: widget.selected ? WsPalette.lift1 : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: widget.destination.key,
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(WsShape.control),
              focusColor: WsPalette.accentSoft,
              hoverColor: WsPalette.card.withValues(alpha: 0.6),
              child: Container(
                height: 52,
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(WsShape.control),
                  border: Border.all(
                    color: _focused
                        ? WsPalette.focus
                        : (widget.selected
                              ? WsPalette.border
                              : Colors.transparent),
                    width: _focused ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      widget.selected
                          ? widget.destination.selectedIcon
                          : widget.destination.icon,
                      size: 20,
                      color: iconColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: (widget.selected ? type.bodyStrong : type.body)
                            .copyWith(color: labelColor),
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

class _DesktopTopStrip extends StatelessWidget {
  const _DesktopTopStrip({
    required this.searchLabel,
    required this.languageLabel,
    required this.onToggleLanguage,
    required this.notificationsAction,
    required this.accountInitials,
    required this.accountName,
    required this.accountEmail,
    required this.settingsLabel,
    required this.signOutLabel,
    required this.onSettings,
    required this.onSignOut,
  });

  final String searchLabel;
  final String languageLabel;
  final VoidCallback onToggleLanguage;
  final Widget? notificationsAction;
  final String accountInitials;
  final String accountName;
  final String accountEmail;
  final String settingsLabel;
  final String signOutLabel;
  final VoidCallback onSettings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 40),
      decoration: const BoxDecoration(
        color: WsPalette.page,
        border: Border(bottom: BorderSide(color: WsPalette.border)),
      ),
      child: Row(
        children: [
          const Spacer(),
          _LanguagePillButton(
            key: const Key('workshop-language'),
            label: languageLabel,
            onTap: onToggleLanguage,
          ),
          if (notificationsAction != null) ...[
            const SizedBox(width: 8),
            notificationsAction!,
          ],
          const SizedBox(width: 8),
          _AccountMenuButton(
            initials: accountInitials,
            accountName: accountName,
            accountEmail: accountEmail,
            settingsLabel: settingsLabel,
            signOutLabel: signOutLabel,
            onSettings: onSettings,
            onSignOut: onSignOut,
          ),
        ],
      ),
    );
  }
}

class _MobileIdentityStrip extends StatelessWidget {
  const _MobileIdentityStrip({
    required this.workshopName,
    required this.brandName,
    required this.notificationsAction,
    required this.accountInitials,
    required this.accountName,
    required this.accountEmail,
    required this.languageLabel,
    required this.settingsLabel,
    required this.signOutLabel,
    required this.onToggleLanguage,
    required this.onSettings,
    required this.onSignOut,
    this.identitySwitcher,
  });

  final String workshopName;
  final String brandName;
  final Widget? notificationsAction;
  final String accountInitials;
  final String accountName;
  final String accountEmail;
  final String languageLabel;
  final String settingsLabel;
  final String signOutLabel;
  final VoidCallback onToggleLanguage;
  final VoidCallback onSettings;
  final VoidCallback onSignOut;
  final Widget? identitySwitcher;

  @override
  Widget build(BuildContext context) {
    final compact = context.isPhone;
    final hasSwitcher = identitySwitcher != null;
    return Container(
      // Exact legacy height when there is no switcher, so the strip and every
      // screen below it stay pixel-identical; grows only for management users.
      height: hasSwitcher ? null : 56,
      constraints: hasSwitcher ? const BoxConstraints(minHeight: 56) : null,
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: compact ? 16 : 24,
        vertical: hasSwitcher ? 6 : 0,
      ),
      decoration: const BoxDecoration(
        color: WsPalette.page,
        border: Border(bottom: BorderSide(color: WsPalette.border)),
      ),
      child: Row(
        children: [
          const _BrandMark(),
          const SizedBox(width: 12),
          if (!compact) ...[
            Text(
              brandName,
              style: context.wsType.cardTitle.copyWith(color: WsPalette.ink),
            ),
            const SizedBox(width: 12),
            Container(width: 1, height: 18, color: WsPalette.border),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  workshopName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.wsType.meta.copyWith(color: WsPalette.muted),
                ),
                ?identitySwitcher,
              ],
            ),
          ),
          if (notificationsAction != null) ...[
            notificationsAction!,
            const SizedBox(width: 8),
          ],
          _AccountMenuButton(
            initials: accountInitials,
            accountName: accountName,
            accountEmail: accountEmail,
            languageLabel: languageLabel,
            settingsLabel: settingsLabel,
            signOutLabel: signOutLabel,
            onToggleLanguage: onToggleLanguage,
            onSettings: onSettings,
            onSignOut: onSignOut,
          ),
        ],
      ),
    );
  }
}

class _FloatingDock extends StatelessWidget {
  const _FloatingDock({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.navigationLabel,
  });

  final List<WsShellDestination> destinations;
  final int? selectedIndex;
  final ValueChanged<int> onSelected;
  final String navigationLabel;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final share = width < WsBreakpoints.phone;
    return Semantics(
      container: true,
      label: navigationLabel,
      child: Container(
        height: 68,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(WsShape.card),
          boxShadow: WsPalette.lift2,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(WsShape.card),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                border: Border.all(color: WsPalette.border),
                borderRadius: BorderRadius.circular(WsShape.card),
              ),
              child: Row(
                mainAxisSize: share ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  for (var index = 0; index < destinations.length; index++)
                    if (share)
                      Expanded(
                        flex: index == selectedIndex ? 3 : 1,
                        child: _DockItem(
                          destination: destinations[index],
                          selected: index == selectedIndex,
                          expand: true,
                          onTap: () => onSelected(index),
                        ),
                      )
                    else
                      _DockItem(
                        destination: destinations[index],
                        selected: index == selectedIndex,
                        expand: false,
                        onTap: () => onSelected(index),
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

class _DockItem extends StatefulWidget {
  const _DockItem({
    required this.destination,
    required this.selected,
    required this.expand,
    required this.onTap,
  });

  final WsShellDestination destination;
  final bool selected;
  final bool expand;
  final VoidCallback onTap;

  @override
  State<_DockItem> createState() => _DockItemState();
}

class _DockItemState extends State<_DockItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.selected ? WsPalette.onAccent : WsPalette.muted;
    final showIcon =
        !(widget.selected &&
            widget.expand &&
            MediaQuery.sizeOf(context).width < 384);
    final duration = ReduceMotion.duration(
      context,
      const Duration(milliseconds: 180),
    );

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.destination.label,
      child: Tooltip(
        message: widget.destination.label,
        excludeFromSemantics: true,
        child: FocusableActionDetector(
          onShowFocusHighlight: (focused) => setState(() => _focused = focused),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: widget.destination.key,
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(WsShape.control),
              focusColor: WsPalette.accentSoft,
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOut,
                constraints: const BoxConstraints(minHeight: 48, minWidth: 44),
                padding: EdgeInsets.symmetric(
                  horizontal: widget.selected ? 14 : 10,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: widget.selected
                      ? WsPalette.accent
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(WsShape.control),
                  border: Border.all(
                    color: _focused ? WsPalette.focus : Colors.transparent,
                    width: _focused ? 2 : 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showIcon)
                      Icon(
                        widget.selected
                            ? widget.destination.selectedIcon
                            : widget.destination.icon,
                        size: 20,
                        color: fg,
                      ),
                    if (widget.selected) ...[
                      if (showIcon) const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          widget.destination.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.wsType.meta.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w600,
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
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[ws.accent, ws.accentHover],
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: WsPalette.lift1,
      ),
      child: Text(
        'TR',
        style: context.wsType.meta.copyWith(
          color: ws.onAccent,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _AvatarBadge extends StatelessWidget {
  const _AvatarBadge({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: WsPalette.accentSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials.isEmpty ? 'WA' : initials,
        style: context.wsType.meta.copyWith(
          color: WsPalette.accent,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _LanguagePillButton extends StatefulWidget {
  const _LanguagePillButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  @override
  State<_LanguagePillButton> createState() => _LanguagePillButtonState();
}

class _LanguagePillButtonState extends State<_LanguagePillButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        child: Container(
          decoration: BoxDecoration(
            color: WsPalette.card,
            borderRadius: BorderRadius.circular(WsShape.pill),
            boxShadow: WsPalette.lift1,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(WsShape.pill),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(WsShape.pill),
                  border: Border.all(
                    color: _focused ? WsPalette.focus : WsPalette.border,
                    width: _focused ? 2 : 1,
                  ),
                ),
                child: Text(
                  widget.label,
                  style: context.wsType.meta.copyWith(color: WsPalette.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _AccountMenuAction { language, settings, signOut }

class _AccountMenuButton extends StatelessWidget {
  const _AccountMenuButton({
    required this.initials,
    required this.accountName,
    required this.accountEmail,
    required this.settingsLabel,
    required this.signOutLabel,
    required this.onSettings,
    required this.onSignOut,
    this.languageLabel,
    this.onToggleLanguage,
  });

  final String initials;
  final String accountName;
  final String accountEmail;
  final String settingsLabel;
  final String signOutLabel;
  final VoidCallback onSettings;
  final VoidCallback onSignOut;
  final String? languageLabel;
  final VoidCallback? onToggleLanguage;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return PopupMenuButton<_AccountMenuAction>(
      key: const Key('workshop-account-menu'),
      tooltip: accountName,
      color: WsPalette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WsShape.control),
        side: const BorderSide(color: WsPalette.border),
      ),
      onSelected: (action) {
        switch (action) {
          case _AccountMenuAction.language:
            onToggleLanguage?.call();
          case _AccountMenuAction.settings:
            onSettings();
          case _AccountMenuAction.signOut:
            onSignOut();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<_AccountMenuAction>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                accountName,
                style: type.cardTitle.copyWith(color: WsPalette.ink),
              ),
              if (accountEmail.isNotEmpty)
                Text(
                  accountEmail,
                  style: type.meta.copyWith(color: WsPalette.muted),
                ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        if (languageLabel != null && onToggleLanguage != null)
          PopupMenuItem<_AccountMenuAction>(
            value: _AccountMenuAction.language,
            child: Text(
              languageLabel!,
              style: type.body.copyWith(color: WsPalette.ink),
            ),
          ),
        PopupMenuItem<_AccountMenuAction>(
          value: _AccountMenuAction.settings,
          child: Text(
            settingsLabel,
            style: type.body.copyWith(color: WsPalette.ink),
          ),
        ),
        PopupMenuItem<_AccountMenuAction>(
          key: const Key('workshop-menu-signout'),
          value: _AccountMenuAction.signOut,
          child: Text(
            signOutLabel,
            style: type.body.copyWith(color: WsPalette.danger),
          ),
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Center(child: _AvatarBadge(initials: initials)),
        ),
      ),
    );
  }
}
