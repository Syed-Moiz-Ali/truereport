/// M3-07 platform billing console (`/billing`): the organisation
/// subscription directory (plan, lifecycle, period, quick meters) and the
/// read-only plan catalogue. Reachable only for OWNER/BILLING - the same
/// predicate the server billing matcher enforces - via the profile
/// administration ledger (`platformBillingVisible`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'billing_cards.dart';
import 'billing_directory_rows.dart';
import 'billing_providers.dart';

/// Lifecycle codes served by the billing API; the filter shows them as data.
// The M3 billing lifecycle is a server enum, not a /reference/statuses set;
// the codes only drive the query parameter and are rendered verbatim.
// gate-allow: codes - no local label/tone table exists for them.
const List<String> billingStatusCodes = <String>[
  'TRIALING',
  'ACTIVE',
  'PAST_DUE',
  'SUSPENDED',
  'CANCELLED',
];

class BillingConsolePage extends ConsumerStatefulWidget {
  const BillingConsolePage({super.key});

  @override
  ConsumerState<BillingConsolePage> createState() => _BillingConsolePageState();
}

class _BillingConsolePageState extends ConsumerState<BillingConsolePage> {
  String _tab = 'subscriptions';
  String _status = '';
  int _page = 0;

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _setStatus(String status) {
    setState(() {
      _status = status;
      _page = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final query = BillingDirectoryQuery(status: _status, page: _page);
    final subscriptions = ref.watch(billingSubscriptionsProvider(query));
    final plans = ref.watch(billingPlansProvider);

    return SingleChildScrollView(
      key: const Key('billing-console'),
      padding: context.ptGutterInsets.add(
        const EdgeInsetsDirectional.only(top: 24, bottom: 96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.fieldWorkshopCapacity),
                  style: type.display,
                ),
              ),
              PtIconButton(
                key: const Key('billing-console-refresh'),
                icon: Icons.refresh_rounded,
                semanticLabel: strings(CommonKeys.buttonRefresh),
                onPressed: () {
                  ref.invalidate(billingSubscriptionsProvider);
                  ref.invalidate(billingPlansProvider);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: PtSegmented<String>(
                key: const Key('billing-console-tabs'),
                values: const <String>['subscriptions', 'plans'],
                selected: _tab,
                labelOf: (value) => value == 'plans'
                    ? strings(PlatformAdminKeys.pageTemplatesTitle)
                    : strings(PlatformAdminKeys.navWorkshops),
                onChanged: (value) => setState(() => _tab = value),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_tab == 'plans')
            plans.when(
              loading: () => const _DirectorySkeleton(),
              error: (_, _) => PtError(
                key: const Key('billing-plans-error'),
                message: strings(CommonKeys.stateError),
                retryLabel: strings(PlatformAdminKeys.taxonomyRetry),
                onRetry: () => ref.invalidate(billingPlansProvider),
              ),
              data: (items) => items.isEmpty
                  ? PtEmpty(
                      key: const Key('billing-plans-empty'),
                      icon: Icons.sell_outlined,
                      title: strings(PlatformAdminKeys.taxonomyEmpty),
                      message: strings(PlatformAdminKeys.taxonomyEmpty),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) const SizedBox(height: 12),
                          BillingPlanCard(plan: items[i]),
                        ],
                      ],
                    ),
            )
          else ...[
            BillingStatusFilters(
              statuses: billingStatusCodes,
              selected: _status,
              onChanged: _setStatus,
            ),
            const SizedBox(height: 12),
            subscriptions.when(
              loading: () => const _DirectorySkeleton(),
              error: (_, _) => PtError(
                key: const Key('billing-subscriptions-error'),
                message: strings(CommonKeys.stateError),
                retryLabel: strings(PlatformAdminKeys.taxonomyRetry),
                onRetry: () => ref.invalidate(billingSubscriptionsProvider),
              ),
              data: (page) => page.items.isEmpty
                  ? PtEmpty(
                      key: const Key('billing-subscriptions-empty'),
                      icon: Icons.receipt_long_outlined,
                      title: strings(PlatformAdminKeys.emptyWorkshopsTitle),
                      message: strings(PlatformAdminKeys.emptyWorkshopsBody),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PtSurface(
                          key: const Key('billing-subscriptions-list'),
                          tone: PtSurfaceTone.table,
                          padding: EdgeInsets.zero,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < page.items.length; i++) ...[
                                if (i > 0)
                                  const Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: PtPalette.border,
                                  ),
                                BillingSubscriptionRow(
                                  summary: page.items[i],
                                  onTap: () => _navigate(
                                    '/billing/${page.items[i].organisationId}',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        BillingPager(
                          page: page.page,
                          pages: page.pages,
                          onPrevious: page.page > 0
                              ? () => setState(() => _page = page.page - 1)
                              : null,
                          onNext: page.page + 1 < page.pages
                              ? () => setState(() => _page = page.page + 1)
                              : null,
                        ),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DirectorySkeleton extends StatelessWidget {
  const _DirectorySkeleton();

  @override
  Widget build(BuildContext context) {
    return const PtSurface(
      key: Key('billing-directory-loading'),
      padding: EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtSkeleton(height: 20),
          SizedBox(height: 14),
          PtSkeleton(height: 20),
          SizedBox(height: 14),
          PtSkeleton(height: 20),
          SizedBox(height: 14),
          PtSkeleton(height: 20),
        ],
      ),
    );
  }
}
