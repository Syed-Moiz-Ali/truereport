import 'package:flutter/material.dart';
import 'package:technician_app/src/features/auth/signin/technician_sign_in_view.dart';

enum PreviewAuthState { normal, error, submitting, offline }

class PreviewAuthData {
  const PreviewAuthData({required this.arabic});

  final bool arabic;

  Map<String, String> get messages => arabic ? _ar : _en;

  String get languageLabel => arabic ? 'English' : 'العربية';

  String get errorText => arabic
      ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
      : 'Email or password is incorrect.';
}

class AuthPreviewScreen extends StatefulWidget {
  const AuthPreviewScreen({
    required this.data,
    required this.state,
    this.onSubmitCount,
    super.key,
  });

  final PreviewAuthData data;
  final PreviewAuthState state;
  final VoidCallback? onSubmitCount;

  @override
  State<AuthPreviewScreen> createState() => _AuthPreviewScreenState();
}

class _AuthPreviewScreenState extends State<AuthPreviewScreen> {
  late final TextEditingController _email = TextEditingController(
    text: widget.state == PreviewAuthState.normal ? '' : 'ahmed@workshop.ae',
  );
  late final TextEditingController _password = TextEditingController(
    text: widget.state == PreviewAuthState.normal ? '' : '••••••••',
  );
  final _formKey = GlobalKey<FormState>();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _submitting = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting =
        widget.state == PreviewAuthState.submitting || _submitting;
    return TechnicianSignInView(
      emailController: _email,
      passwordController: _password,
      formKey: _formKey,
      emailFocus: _emailFocus,
      passwordFocus: _passwordFocus,
      languageLabel: widget.data.languageLabel,
      onToggleLanguage: () {},
      submitting: isSubmitting,
      offline: widget.state == PreviewAuthState.offline,
      errorText: widget.state == PreviewAuthState.error
          ? widget.data.errorText
          : null,
      onValidateEmail: (v) =>
          (v == null || v.trim().isEmpty) ? 'Required' : null,
      onValidateRequired: (v) =>
          (v == null || v.trim().isEmpty) ? 'Required' : null,
      onSubmit: () {
        if (isSubmitting) return;
        setState(() => _submitting = true);
        widget.onSubmitCount?.call();
      },
    );
  }
}

const _en = <String, String>{
  'appTitle': 'TrueReport',
  'roleTechnician': 'Technician',
  'technicianSignInHeadline': 'Every inspection, started right.',
  'technicianSignInTagline':
      'Sign in with the workshop account your admin created.',
  'technicianSignInSheetTitle': 'Technician sign in',
  'technicianSignInSheetBody':
      'Use the account your workshop admin created.',
  'emailLabel': 'Email',
  'passwordLabel': 'Password',
  'technicianEmailHint': 'name@workshop.com',
  'technicianPasswordHint': 'Enter your password',
  'showPassword': 'Show password',
  'hidePassword': 'Hide password',
  'signInButton': 'Sign in',
  'signingIn': 'Signing in…',
  'invalidCredentials': 'Email or password is incorrect.',
  'networkError': 'Cannot reach the server. Check your connection.',
  'genericError': 'Something went wrong. Try again.',
  'requiredField': 'This field is required.',
  'invalidEmail': 'Enter a valid email address.',
  'technicianSignInOffline': "You're offline. Connect to sign in.",
  'technicianSignInAccessLine':
      'Workshop access only. Contact your admin for access.',
  'technicianSignInProofInspections': '30-point inspections',
  'technicianSignInProofOffline': 'Works offline',
  'technicianSignInProofVerified': 'Workshop-verified',
};

const _ar = <String, String>{
  'appTitle': 'TrueReport',
  'roleTechnician': 'فني',
  'technicianSignInHeadline': 'كل فحص يبدأ بالشكل الصحيح.',
  'technicianSignInTagline': 'سجّل الدخول بحساب الورشة الذي أنشأه المسؤول.',
  'technicianSignInSheetTitle': 'تسجيل دخول الفني',
  'technicianSignInSheetBody': 'استخدم الحساب الذي أنشأه مسؤول الورشة.',
  'emailLabel': 'البريد الإلكتروني',
  'passwordLabel': 'كلمة المرور',
  'technicianEmailHint': 'tech@workshop.ae',
  'technicianPasswordHint': 'أدخل كلمة المرور',
  'showPassword': 'إظهار كلمة المرور',
  'hidePassword': 'إخفاء كلمة المرور',
  'signInButton': 'تسجيل الدخول',
  'signingIn': 'جارٍ تسجيل الدخول…',
  'invalidCredentials': 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
  'networkError': 'تعذر الاتصال بالخادم. تحقق من الشبكة.',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'requiredField': 'هذا الحقل مطلوب.',
  'invalidEmail': 'أدخل بريدًا إلكترونيًا صحيحًا.',
  'technicianSignInOffline': 'أنت غير متصل. اتصل بالإنترنت لتسجيل الدخول.',
  'technicianSignInAccessLine':
      'للوصول من الورشة فقط. تواصل مع المسؤول للمساعدة.',
  'technicianSignInProofInspections': 'فحص من 30 نقطة',
  'technicianSignInProofOffline': 'يعمل دون اتصال',
  'technicianSignInProofVerified': 'معتمد من الورشة',
};
