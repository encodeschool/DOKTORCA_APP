import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import 'sms_gateway_screen.dart';

/// Sign in or create an account. On success [onSignedIn] switches the app to the main screens.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onSignedIn,
    this.onClose,
  });
  final VoidCallback onSignedIn;
  final VoidCallback? onClose;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  bool _registering = false;
  bool _busy = false;
  String? _challengeId;
  String? _info;
  String? _error;
  Timer? _resendTimer;
  int _resendSeconds = 0;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _code.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  void _resetVerification() {
    _challengeId = null;
    _code.clear();
    _info = null;
    _resendTimer?.cancel();
    _resendSeconds = 0;
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() {
      _info = Strings.t('verificationCodeSent');
      _resendSeconds = 60;
    });
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendSeconds = _resendSeconds > 0 ? _resendSeconds - 1 : 0;
        if (_resendSeconds == 0) timer.cancel();
      });
    });
  }

  Future<void> _requestCode() async {
    final phoneNumber = normalizePhoneNumber(_phone.text);
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(phoneNumber)) {
      setState(() => _error = Strings.t('invalidPhoneNumber'));
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      _challengeId = await ApiClient.instance.requestRegistrationCode(
        _email.text.trim(),
        phoneNumber,
        'PATIENT',
      );
      _code.clear();
      if (mounted) _startResendCooldown();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (_registering && _challengeId == null) {
      await _requestCode();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final api = ApiClient.instance;
      if (_registering) {
        final ticket = await api.verifyRegistrationCode(
          _challengeId!,
          _code.text.trim(),
        );
        await api.register(
          _name.text.trim(),
          _email.text.trim(),
          _password.text,
          _phone.text.trim(),
          ticket,
        );
      } else {
        await api.login(_email.text.trim(), _password.text);
      }
      widget.onSignedIn();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          final wide =
              constraints.maxWidth >= 760 && constraints.maxHeight >= 820;
          if (wide) {
            return SizedBox(
              height: constraints.maxHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _brandPanel(context, wide: true)),
                  Expanded(child: _formPanel(context, wide: true)),
                ],
              ),
            );
          }
          return SingleChildScrollView(
            child: Column(
              children: [
                _brandPanel(context, wide: false),
                _formPanel(context, wide: false),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _brandPanel(BuildContext context, {required bool wide}) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final mark = ClipRRect(
      borderRadius: BorderRadius.circular(wide ? 18 : 14),
      child: Image.asset('assets/icon.png',
          width: wide ? 68 : 46, height: wide ? 68 : 46),
    );
    if (!wide) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
        decoration: BoxDecoration(
          color: scheme.primary,
          borderRadius:
              const BorderRadius.vertical(bottom: Radius.circular(28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              mark,
              const SizedBox(width: 12),
              Text('Salomat',
                  style: text.titleLarge?.copyWith(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  )),
              const Spacer(),
              if (widget.onClose != null)
                IconButton(
                  tooltip: Strings.t('close'),
                  onPressed: widget.onClose,
                  color: scheme.onPrimary,
                  icon: const Icon(Icons.close),
                ),
            ]),
            const SizedBox(height: 24),
            Text(Strings.t('authBrandHeadline'),
                style: text.headlineSmall?.copyWith(
                  color: scheme.onPrimary,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                )),
            const SizedBox(height: 8),
            Text(Strings.t('authBrandDescription'),
                style: text.bodyMedium?.copyWith(
                  color: scheme.onPrimary.withAlpha(205),
                  height: 1.5,
                )),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(48),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.primary.withAlpha(210)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            mark,
            const SizedBox(width: 14),
            Text('Salomat',
                style: text.headlineSmall?.copyWith(
                  color: scheme.onPrimary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                )),
            const Spacer(),
            if (widget.onClose != null)
              IconButton(
                tooltip: Strings.t('close'),
                onPressed: widget.onClose,
                color: scheme.onPrimary,
                icon: const Icon(Icons.close),
              ),
          ]),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Strings.t('authBrandEyebrow').toUpperCase(),
                  style: text.labelMedium?.copyWith(
                    color: scheme.secondary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  )),
              const SizedBox(height: 18),
              Text(Strings.t('authBrandHeadline'),
                  style: text.displaySmall?.copyWith(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.w700,
                    height: 1.02,
                    letterSpacing: -1.5,
                  )),
              const SizedBox(height: 18),
              Text(Strings.t('authBrandDescription'),
                  style: text.titleMedium?.copyWith(
                    color: scheme.onPrimary.withAlpha(205),
                    height: 1.6,
                  )),
              const SizedBox(height: 28),
              Row(children: [
                Icon(Icons.add_rounded, color: scheme.secondary, size: 22),
                const SizedBox(width: 8),
                Flexible(
                    child: Text(Strings.t('authBrandFootnote'),
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w600,
                        ))),
              ]),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _formPanel(BuildContext context, {required bool wide}) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: wide ? 42 : 16,
          vertical: wide ? 48 : 30,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: GlassSurface(
              padding: EdgeInsets.all(wide ? 32 : 22),
              radius: 28,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      Strings.t(_registering ? 'register' : 'login')
                          .toUpperCase(),
                      style: text.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      )),
                  const SizedBox(height: 12),
                  Text(Strings.t(_registering ? 'register' : 'authWelcome'),
                      style: text.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800, letterSpacing: -0.8)),
                  const SizedBox(height: 8),
                  Text(
                      Strings.t(_registering
                          ? 'authRegisterIntro'
                          : 'authLoginIntro'),
                      style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant, height: 1.5)),
                  const SizedBox(height: 24),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                          value: false, label: Text(Strings.t('login'))),
                      ButtonSegment(
                          value: true, label: Text(Strings.t('register'))),
                    ],
                    selected: {_registering},
                    onSelectionChanged: (selection) => setState(() {
                      _registering = selection.first;
                      _error = null;
                      _resetVerification();
                    }),
                  ),
                  const SizedBox(height: 22),
                  if (_registering) ...[
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration:
                          InputDecoration(labelText: Strings.t('fullName')),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: InputDecoration(
                      labelText: Strings.t('email'),
                      prefixIcon: const Icon(Icons.mail_outline_rounded),
                    ),
                    onChanged: (_) => setState(_resetVerification),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    autofillHints: [
                      _registering
                          ? AutofillHints.newPassword
                          : AutofillHints.password
                    ],
                    decoration: InputDecoration(
                      labelText: Strings.t('password'),
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                    ),
                  ),
                  if (_registering) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      decoration: InputDecoration(
                        labelText: Strings.t('phoneNumber'),
                        hintText: '+998901234567',
                        prefixIcon: const Icon(Icons.phone_outlined),
                      ),
                      onChanged: (_) => setState(_resetVerification),
                    ),
                    if (_challengeId != null) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: _code,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        maxLength: 6,
                        decoration: InputDecoration(
                          labelText: Strings.t('verificationCode'),
                          prefixIcon: const Icon(Icons.verified_user_outlined),
                          counterText: '',
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed:
                              _busy || _resendSeconds > 0 ? null : _requestCode,
                          child: Text(_resendSeconds > 0
                              ? '${Strings.t('resendVerificationCode')} (${_resendSeconds}s)'
                              : Strings.t('resendVerificationCode')),
                        ),
                      ),
                    ],
                  ],
                  if (_info != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child:
                          Text(_info!, style: TextStyle(color: scheme.primary)),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child:
                          Text(_error!, style: TextStyle(color: scheme.error)),
                    ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(Strings.t(_registering
                            ? _challengeId == null
                                ? 'sendVerificationCode'
                                : 'verifyCreateAccount'
                            : 'login')),
                  ),
                  const SizedBox(height: 14),
                  Text(Strings.t('authPrivacyNote'),
                      textAlign: TextAlign.center,
                      style: text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const SmsGatewayScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.sms_outlined, size: 18),
                    label: Text(Strings.t('smsGatewayTitle')),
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
