import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/templates/template_pills.dart';
import 'package:workshop_admin_app/src/models.dart';

/// Create a template — only its name.
///
/// Service type, vehicle type and description are edited exactly once in the
/// builder's Details step. Creating the record first gives the builder a stable
/// id; the defaults below keep the template valid until Details is saved.
class TemplateCreatePage extends ConsumerStatefulWidget {
  const TemplateCreatePage({super.key});

  @override
  ConsumerState<TemplateCreatePage> createState() => _TemplateCreatePageState();
}

class _TemplateCreatePageState extends ConsumerState<TemplateCreatePage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = UiStrings.of(context);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final created = await ref
          .read(adminApiProvider)
          .createTemplate(
            name: _name.text.trim(),
            serviceType: 'FULL',
            vehicleType: 'CAR',
          );
      if (mounted) {
        Navigator.of(context).pop<TemplateDetail>(created);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = t(WorkshopAdminKeys.actionFailed);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final ws = context.ws;
    final width = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: ws.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: ws.topBarHeight,
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: ws.pageGutter(width),
              ),
              decoration: BoxDecoration(
                color: ws.surface,
                border: BorderDirectional(bottom: BorderSide(color: ws.border)),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: ws.contentMaxWidth),
                  child: Row(
                    children: [
                      WorkshopIconButton(
                        icon: Directionality.of(context) == TextDirection.rtl
                            ? Icons.arrow_forward
                            : Icons.arrow_back,
                        semanticLabel: t(WorkshopAdminKeys.commonBack),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          t(WorkshopAdminKeys.newTemplate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ws.bodyStrong.copyWith(color: ws.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: ws.pagePadding(width),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 16),
                          Text(
                            t(WorkshopAdminKeys.newTemplate),
                            style: ws.pageTitle.copyWith(
                              fontSize: width < 520 ? 26 : 30,
                              letterSpacing: -0.6,
                              color: ws.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            t(WorkshopAdminKeys.templatesSubtitle),
                            style: ws.meta.copyWith(color: ws.muted),
                          ),
                          const SizedBox(height: 22),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: ws.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: ws.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                WorkshopTextField(
                                  key: const Key('template-create-name'),
                                  controller: _name,
                                  label: t(WorkshopAdminKeys.templateName),
                                  hint: t(WorkshopAdminKeys.templateName),
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  validator: (value) =>
                                      (value == null || value.trim().isEmpty)
                                      ? t(WorkshopAdminKeys.requiredField)
                                      : null,
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    _error!,
                                    style: ws.meta.copyWith(color: ws.danger),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: ws.surface,
                border: BorderDirectional(top: BorderSide(color: ws.border)),
              ),
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: ws.pageGutter(width),
                vertical: 12,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TemplatePillButton(
                        label: t(WorkshopAdminKeys.cancel),
                        variant: TemplatePillVariant.ghost,
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 10),
                      TemplatePillButton(
                        label: t(WorkshopAdminKeys.create),
                        icon: Icons.add,
                        loading: _busy,
                        onPressed: _busy ? null : _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
