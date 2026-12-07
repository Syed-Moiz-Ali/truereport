import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

class CompletedReceiptEntry {
  const CompletedReceiptEntry({
    required this.label,
    required this.value,
    this.ltr = false,
  });

  final String label;
  final String value;
  final bool ltr;
}

/// Presentational Pit Lane handover confirmation screen.
class CompletedView extends StatelessWidget {
  const CompletedView({
    required this.loading,
    required this.hasError,
    required this.errorTitle,
    required this.errorBody,
    required this.retryLabel,
    required this.onRetry,
    required this.title,
    required this.body,
    required this.receiptEntries,
    required this.primaryLabel,
    required this.onPrimary,
    this.statusLabel,
    this.statusTone = PitTone.neutral,
    super.key,
  });

  static const double maxWidth = 520;

  final bool loading;
  final bool hasError;
  final String errorTitle;
  final String errorBody;
  final String retryLabel;
  final VoidCallback onRetry;

  final String title;
  final String body;
  final String? statusLabel;
  final PitTone statusTone;
  final List<CompletedReceiptEntry> receiptEntries;
  final String primaryLabel;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    if (loading) {
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsetsDirectional.all(pit.space.s24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(
                      child: PitSkeleton(
                        width: 96,
                        height: 96,
                        radius: 48,
                      ),
                    ),
                    SizedBox(height: pit.space.s24),
                    const Center(child: PitSkeleton(width: 220, height: 28)),
                    SizedBox(height: pit.space.s12),
                    const Center(child: PitSkeleton(width: 140, height: 18)),
                    SizedBox(height: pit.space.s24),
                    const PitSkeleton(height: 220),
                    SizedBox(height: pit.space.s24),
                    const PitSkeleton(height: 56),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (hasError) {
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsetsDirectional.all(pit.space.s24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PitError(
                      title: errorTitle,
                      body: errorBody,
                      retryLabel: retryLabel,
                      onRetry: onRetry,
                    ),
                    SizedBox(height: pit.space.s12),
                    PitButton(
                      key: const Key('completed-back-to-jobs'),
                      label: primaryLabel,
                      variant: PitButtonVariant.text,
                      expand: true,
                      onPressed: onPrimary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.all(pit.space.s24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: _SuccessMark()),
                  SizedBox(height: pit.space.s24),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      height: 32 / 26,
                      fontWeight: FontWeight.w800,
                    ).copyWith(color: pit.colors.ink),
                  ),
                  SizedBox(height: pit.space.s8),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 22 / 15,
                    ).copyWith(color: pit.colors.ink2),
                  ),
                  if (statusLabel != null && statusLabel!.trim().isNotEmpty) ...[
                    SizedBox(height: pit.space.s12),
                    Center(
                      child: PitPill(
                        key: const Key('completed-status-pill'),
                        label: statusLabel!,
                        tone: statusTone,
                      ),
                    ),
                  ],
                  if (receiptEntries.isNotEmpty) ...[
                    SizedBox(height: pit.space.s24),
                    PitList(
                      key: const Key('completed-receipt'),
                      children: [
                        for (final entry in receiptEntries)
                          Padding(
                            padding: EdgeInsetsDirectional.symmetric(
                              horizontal: pit.space.s16,
                              vertical: pit.space.s12,
                            ),
                            child: entry.ltr
                                ? _LtrKeyValue(
                                    label: entry.label,
                                    value: entry.value,
                                  )
                                : PitKeyValue(
                                    label: entry.label,
                                    value: entry.value,
                                  ),
                          ),
                      ],
                    ),
                  ],
                  SizedBox(height: pit.space.s24),
                  PitButton(
                    key: const Key('completed-back-to-jobs'),
                    label: primaryLabel,
                    icon: rtl ? Icons.arrow_back : Icons.arrow_forward,
                    expand: true,
                    onPressed: onPrimary,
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

class _SuccessMark extends StatelessWidget {
  const _SuccessMark();

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final (successFg, successBg) = pit.tones.pair(PitTone.success);
    final duration = pit.motion.slow(context);

    return TweenAnimationBuilder<double>(
      key: const Key('completed-success-mark'),
      tween: Tween<double>(begin: duration == Duration.zero ? 1.0 : 0.88, end: 1.0),
      duration: duration,
      curve: pit.motion.enter,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        child: child,
      ),
      child: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(
          color: successBg,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.check_rounded,
          size: 48,
          color: successFg,
        ),
      ),
    );
  }
}

class _LtrKeyValue extends StatelessWidget {
  const _LtrKeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
          ),
        ),
        SizedBox(width: pit.space.s12),
        Expanded(
          flex: 6,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              textAlign: rtl ? TextAlign.right : TextAlign.left,
              style: pit.type.body.copyWith(color: pit.colors.ink),
            ),
          ),
        ),
      ],
    );
  }
}
