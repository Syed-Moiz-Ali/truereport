import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../platform_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import 'atlas/password_policy.dart';
import 'atlas/staff_error_messages.dart';

/// Workshop create (`/workshops/new`) and edit (`/workshops/:id/edit`) page
/// rendered inside [PtShell].
class WorkshopFormPage extends ConsumerWidget {
  const WorkshopFormPage({super.key, this.workshopId, this.workshop});

  final String? workshopId;
  final HierarchyWorkshop? workshop;

  void _navigate(BuildContext context, String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);

    if (workshop != null || workshopId == null) {
      return _WorkshopFormBody(workshop: workshop);
    }

    final hierarchyAsync = ref.watch(hierarchyStateProvider);
    return hierarchyAsync.when(
      loading: () => PtShell(
        currentRoute: '/workshops',
        onNavigate: (route) => _navigate(context, route),
        child: const _WorkshopFormLoading(),
      ),
      error: (_, _) => PtShell(
        currentRoute: '/workshops',
        onNavigate: (route) => _navigate(context, route),
        child: Padding(
          padding: context.ptGutterInsets.add(
            const EdgeInsets.symmetric(vertical: 24),
          ),
          child: PtError(
            key: const Key('workshop-form-load-error'),
            message: strings(CommonKeys.stateError),
            retryLabel: strings(PlatformAdminKeys.dashboardInsightsRetry),
            onRetry: () => ref.invalidate(hierarchyStateProvider),
          ),
        ),
      ),
      data: (response) {
        final match = response.workshops
            .where((w) => w.id == workshopId)
            .firstOrNull;
        if (match == null) {
          return PtShell(
            currentRoute: '/workshops',
            onNavigate: (route) => _navigate(context, route),
            child: Padding(
              padding: context.ptGutterInsets.add(
                const EdgeInsets.symmetric(vertical: 24),
              ),
              child: PtEmpty(
                key: const Key('workshop-form-not-found'),
                icon: Icons.storefront_outlined,
                title: strings(PlatformAdminKeys.emptyWorkshopsTitle),
                message: strings(CommonKeys.stateError),
                action: PtButton(
                  label: strings(CommonKeys.buttonBack),
                  variant: PtButtonVariant.tonal,
                  onPressed: () => _navigate(context, '/workshops'),
                ),
              ),
            ),
          );
        }
        return _WorkshopFormBody(workshop: match);
      },
    );
  }
}

class _WorkshopFormBody extends ConsumerStatefulWidget {
  const _WorkshopFormBody({this.workshop});

  final HierarchyWorkshop? workshop;

  @override
  ConsumerState<_WorkshopFormBody> createState() => _WorkshopFormBodyState();
}

class _WorkshopFormBodyState extends ConsumerState<_WorkshopFormBody> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _adminPasswordController = TextEditingController();
  final _adminConfirmController = TextEditingController();
  final _adminPasswordFocus = FocusNode();
  final _adminConfirmFocus = FocusNode();

  bool _obscurePassword = true;
  late String _timezone;

  /// L4-01 org language config: checked codes (empty = all enabled) and the
  /// organisation default, both edited through the existing workshop update.
  late Set<String> _enabledLanguages;
  late String _defaultLanguage;
  bool _submitting = false;
  String? _formError;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _partialCreatedWorkshopId;
  String? _partialAdminError;

  bool get _isCreate => widget.workshop == null;

  @override
  void initState() {
    super.initState();
    final workshop = widget.workshop;
    _nameController = TextEditingController(text: workshop?.name ?? '');
    _emailController = TextEditingController(
      text: workshop?.contactEmail ?? '',
    );
    _timezone = workshop?.timezone ?? 'Asia/Dubai';
    final enabled = workshop?.enabledLanguages ?? const <String>[];
    _enabledLanguages = enabled.isEmpty
        ? bundledSupportedLanguageCodes.toSet()
        : enabled.toSet();
    _defaultLanguage = workshop?.defaultLanguage ?? 'en';
    if (!_enabledLanguages.contains(_defaultLanguage)) {
      _defaultLanguage = _enabledLanguages.contains('en')
          ? 'en'
          : (_enabledLanguages.isEmpty ? 'en' : _enabledLanguages.first);
    }
  }

  /// Codes the default dropdown may offer: the checked subset, or every
  /// bundled language when nothing is checked (empty = all enabled).
  List<String> get _defaultLanguageOptions => _enabledLanguages.isEmpty
      ? bundledSupportedLanguageCodes
      : bundledSupportedLanguageCodes
            .where(_enabledLanguages.contains)
            .toList(growable: false);

  void _toggleLanguage(String code, bool selected) {
    setState(() {
      if (selected) {
        _enabledLanguages.add(code);
      } else {
        _enabledLanguages.remove(code);
      }
      if (!_enabledLanguages.contains(_defaultLanguage)) {
        _defaultLanguage = _enabledLanguages.contains('en')
            ? 'en'
            : (_enabledLanguages.isEmpty ? 'en' : _enabledLanguages.first);
      }
    });
  }

  /// Bundled selection in constant order plus any server language this UI has
  /// no chip for, so saving never silently drops a live platform language.
  List<String> get _savedEnabledLanguages {
    final preserved = (widget.workshop?.enabledLanguages ?? const <String>[])
        .where((code) => !bundledSupportedLanguageCodes.contains(code));
    return <String>[
      ...bundledSupportedLanguageCodes.where(_enabledLanguages.contains),
      ...preserved,
    ];
  }

  /// Served catalog when available; the current selection is always present
  /// so the field stays valid while loading or after a catalog failure.
  List<String> _timezoneZones(List<String>? catalog) {
    return <String>{...?catalog, _timezone}.toList()..sort();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _adminPasswordController.dispose();
    _adminConfirmController.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _adminPasswordFocus.dispose();
    _adminConfirmFocus.dispose();
    super.dispose();
  }

  String? _validateName(String? value, UiStrings strings) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || text.length < 2) {
      return strings(CommonKeys.validationRequiredField);
    }
    return null;
  }

  String? _validateEmail(String? value, UiStrings strings) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return strings(CommonKeys.validationRequiredField);
    final pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!pattern.hasMatch(text)) {
      return strings(CommonKeys.validationInvalidEmail);
    }
    return null;
  }

  bool _validateAndFocus(UiStrings strings) {
    final nameErr = _validateName(_nameController.text, strings);
    final emailErr = _validateEmail(_emailController.text, strings);
    final passErr = _isCreate
        ? accountPasswordError(strings, _adminPasswordController.text)
        : null;
    final confirmErr = _isCreate
        ? accountPasswordConfirmError(
            strings,
            _adminPasswordController.text,
            _adminConfirmController.text,
          )
        : null;

    setState(() {
      _nameError = nameErr;
      _emailError = emailErr;
      _passwordError = passErr;
      _confirmError = confirmErr;
    });

    if (nameErr != null) {
      _nameFocus.requestFocus();
      return false;
    }
    if (emailErr != null) {
      _emailFocus.requestFocus();
      return false;
    }
    if (passErr != null) {
      _adminPasswordFocus.requestFocus();
      return false;
    }
    if (confirmErr != null) {
      _adminConfirmFocus.requestFocus();
      return false;
    }
    return true;
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _back() {
    final w = widget.workshop;
    if (w != null) {
      _navigate('/workshops/${w.id}');
    } else {
      _navigate('/workshops');
    }
  }

  Future<void> _submit() async {
    final strings = ref.read(uiStringsProvider);
    if (!_validateAndFocus(strings)) return;
    if (_submitting) return;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();

    setState(() {
      _submitting = true;
      _formError = null;
      _partialCreatedWorkshopId = null;
      _partialAdminError = null;
    });

    try {
      final api = ref.read(platformApiProvider);
      final saved = _isCreate
          ? await api.registerWorkshop(
              name: name,
              contactEmail: email,
              timezone: _timezone,
            )
          : await api.updateWorkshop(
              widget.workshop!.id,
              name: name,
              contactEmail: email,
              timezone: _timezone,
              enabledLanguages: _savedEnabledLanguages,
              defaultLanguage: _defaultLanguage,
            );

      if (_isCreate) {
        try {
          await api.createUser(
            email: email,
            displayName: name,
            temporaryPassword: _adminPasswordController.text,
            role: 'WORKSHOP_ADMIN',
            workshopId: saved.id,
          );
        } catch (error) {
          ref.invalidate(hierarchyStateProvider);
          if (!mounted) return;
          setState(() {
            _partialCreatedWorkshopId = saved.id;
            _partialAdminError = staffErrorMessage(strings, error);
          });
          return;
        }
      }

      ref.invalidate(hierarchyStateProvider);
      if (!mounted) return;
      _navigate('/workshops/${saved.id}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _formError = staffErrorMessage(strings, error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final title = _isCreate
        ? strings(PlatformAdminKeys.workshopsNew)
        : strings(PlatformAdminKeys.pageWorkshopsEdit);
    final partialId = _partialCreatedWorkshopId;
    final submitLabel = strings(
      _isCreate ? PlatformAdminKeys.workshopsCreate : CommonKeys.buttonSave,
    );

    final cancelButton = PtButton(
      key: const Key('workshop-form-cancel'),
      label: strings(CommonKeys.buttonCancel),
      variant: PtButtonVariant.ghost,
      onPressed: _submitting ? null : _back,
    );
    final submitButton = PtButton(
      key: const Key('workshop-form-submit'),
      label: submitLabel,
      busy: _submitting,
      onPressed: _submitting ? null : _submit,
    );

    final formColumn = ConstrainedBox(
      key: const Key('workshop-form-column'),
      constraints: const BoxConstraints(maxWidth: 720),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PtIconButton(
                key: const Key('workshop-form-back'),
                icon: Icons.arrow_back_rounded,
                semanticLabel: strings(CommonKeys.buttonBack),
                onPressed: _submitting ? null : _back,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: type.display)),
            ],
          ),
          const SizedBox(height: 16),
          if (partialId != null && _partialAdminError != null) ...[
            PtBanner(
              key: const Key('workshop-partial-admin-banner'),
              tone: PtTone.warning,
              title: strings(PlatformAdminKeys.workshopsPartialAdminTitle),
              message: _partialAdminError!,
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PtButton(
                    key: const Key('workshop-partial-add-admin'),
                    label: strings(PlatformAdminKeys.workshopsAddAdmin),
                    variant: PtButtonVariant.tonal,
                    onPressed: () =>
                        _navigate('/workshops/$partialId?tab=staff'),
                  ),
                  PtButton(
                    key: const Key('workshop-partial-continue'),
                    label: strings(PlatformAdminKeys.workshopsContinue),
                    variant: PtButtonVariant.ghost,
                    onPressed: () => _navigate('/workshops/$partialId'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (_formError != null) ...[
            PtBanner(
              key: const Key('workshop-form-error'),
              tone: PtTone.danger,
              message: _formError!,
            ),
            const SizedBox(height: 16),
          ],
          PtSurface(
            key: const Key('workshop-form-identity-card'),
            header: Text(
              strings(PlatformAdminKeys.sectionWorkshopIdentity),
              style: type.panelTitle,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PtField(
                  key: const Key('input-workshop-name'),
                  label: '${strings(PlatformAdminKeys.fieldWorkshopName)} *',
                  hintText: strings(PlatformAdminKeys.fieldWorkshopName),
                  controller: _nameController,
                  focusNode: _nameFocus,
                  errorText: _nameError,
                  onChanged: (_) {
                    if (_nameError != null) {
                      setState(() => _nameError = null);
                    }
                  },
                ),
                const SizedBox(height: 16),
                PtField(
                  key: const Key('input-workshop-email'),
                  label:
                      '${strings(PlatformAdminKeys.fieldWorkshopContactEmail)} *',
                  hintText: strings(
                    PlatformAdminKeys.fieldWorkshopContactEmail,
                  ),
                  helperText: _isCreate
                      ? strings(PlatformAdminKeys.fieldWorkshopEmailHelper)
                      : null,
                  controller: _emailController,
                  focusNode: _emailFocus,
                  errorText: _emailError,
                  onChanged: (_) {
                    if (_emailError != null) {
                      setState(() => _emailError = null);
                    }
                  },
                ),
                const SizedBox(height: 16),
                PtDropdown(
                  key: const Key('input-workshop-timezone'),
                  label: strings(PlatformAdminKeys.fieldWorkshopTimezone),
                  value: _timezone,
                  items: _timezoneZones(
                    ref.watch(timezonesProvider).asData?.value,
                  ),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _timezone = value);
                    }
                  },
                ),
                if (!_isCreate) ...[
                  const SizedBox(height: 16),
                  // L4-01: tenant language subset + default, saved through
                  // the existing workshop update endpoint (the server
                  // validates against the platform-supported list).
                  Text(
                    strings(PlatformAdminKeys.pageProfileFieldLanguage),
                    style: type.meta,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final language in bundledLanguages)
                        FilterChip(
                          key: Key('org-language-${language.code}'),
                          label: Text(
                            language.nativeName.isEmpty
                                ? language.code.toUpperCase()
                                : language.nativeName,
                          ),
                          selected: _enabledLanguages.contains(language.code),
                          onSelected: _submitting
                              ? null
                              : (selected) =>
                                    _toggleLanguage(language.code, selected),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PtDropdown(
                    key: const Key('input-org-default-language'),
                    label: strings(
                      PlatformAdminKeys.pageLanguagesDefaultLanguage,
                    ),
                    value: _defaultLanguage,
                    items: _defaultLanguageOptions,
                    onChanged: _submitting
                        ? (_) {}
                        : (value) {
                            if (value != null) {
                              setState(() => _defaultLanguage = value);
                            }
                          },
                  ),
                ],
              ],
            ),
          ),
          if (_isCreate) ...[
            const SizedBox(height: 16),
            PtSurface(
              key: const Key('workshop-form-admin-card'),
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    strings(PlatformAdminKeys.sectionWorkshopAdministrator),
                    style: type.panelTitle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    strings(PlatformAdminKeys.sectionWorkshopAdministratorHelp),
                    style: type.meta,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PtField(
                    key: const Key('input-workshop-admin-password'),
                    label: '${strings(CommonKeys.fieldTemporaryPassword)} *',
                    hintText: strings(CommonKeys.fieldTemporaryPassword),
                    helperText: strings(
                      PlatformAdminKeys.addStaffHelperTemporaryPassword,
                    ),
                    controller: _adminPasswordController,
                    focusNode: _adminPasswordFocus,
                    errorText: _passwordError,
                    obscureText: _obscurePassword,
                    suffixIcon: PtIconButton(
                      icon: _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      semanticLabel: strings(CommonKeys.buttonShowPassword),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    onChanged: (_) {
                      if (_passwordError != null) {
                        setState(() => _passwordError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  PtField(
                    key: const Key('input-workshop-admin-password-confirm'),
                    label: '${strings(CommonKeys.fieldConfirmPassword)} *',
                    hintText: strings(CommonKeys.fieldConfirmPassword),
                    controller: _adminConfirmController,
                    focusNode: _adminConfirmFocus,
                    errorText: _confirmError,
                    obscureText: true,
                    onChanged: (_) {
                      if (_confirmError != null) {
                        setState(() => _confirmError = null);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (isDesktop)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                runSpacing: 12,
                children: [cancelButton, submitButton],
              ),
            )
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: cancelButton,
            ),
        ],
      ),
    );

    return PtShell(
      currentRoute: '/workshops',
      onNavigate: _navigate,
      floatingAction: isDesktop
          ? null
          : PtFloatingAction(
              key: const Key('workshop-form-submit'),
              label: submitLabel,
              icon: Icons.check_rounded,
              loading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
      child: SingleChildScrollView(
        padding: context.ptGutterInsets.add(
          EdgeInsets.only(top: 24, bottom: isDesktop ? 32.0 : 96.0),
        ),
        child: Center(child: formColumn),
      ),
    );
  }
}

class _WorkshopFormLoading extends StatelessWidget {
  const _WorkshopFormLoading();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: context.ptGutterInsets.add(
        const EdgeInsets.symmetric(vertical: 24),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: PtLayout.maxReading),
        child: const PtSurface(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PtSkeleton(height: 24),
              SizedBox(height: 16),
              PtSkeleton(height: 48, radius: PtShape.field),
              SizedBox(height: 16),
              PtSkeleton(height: 48, radius: PtShape.field),
            ],
          ),
        ),
      ),
    );
  }
}
