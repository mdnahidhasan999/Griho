// noinspection SpellCheckingInspection
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/design_system/design_system.dart';
import '../providers/auth_controller.dart';

class LinkWaitingScreen extends ConsumerStatefulWidget {
  final String email;

  const LinkWaitingScreen({super.key, required this.email});

  @override
  ConsumerState<LinkWaitingScreen> createState() => _LinkWaitingScreenState();
}

class _LinkWaitingScreenState extends ConsumerState<LinkWaitingScreen> {
  static final RegExp _rawCodePattern = RegExp(r'^[A-Za-z0-9_-]{12,}$');

  final TextEditingController _linkController = TextEditingController();

  bool _autoVerificationStarted = false;
  bool _isVerifying = false;
  bool _verificationSucceeded = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleIncomingVerificationLink();
    });
  }

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _handleIncomingVerificationLink() async {
    if (_autoVerificationStarted || !mounted) return;
    _autoVerificationStarted = true;

    final Uri incomingUri = Uri.base;
    final String? oobCode = _extractCodeFromUri(
      incomingUri,
      requireVerifyEmailMode: true,
    );

    if (oobCode == null || oobCode.isEmpty) {
      return;
    }

    _linkController.text = incomingUri.toString();
    await _verifyEmailCode(oobCode);
  }

  String? _extractCodeFromUri(
    Uri uri, {
    required bool requireVerifyEmailMode,
    int depth = 0,
  }) {
    if (depth > 2) return null;

    final String? mode = uri.queryParameters['mode']?.trim();
    final String? directCode = uri.queryParameters['oobCode']?.trim();

    if (directCode != null && directCode.isNotEmpty) {
      final bool isValidMode = requireVerifyEmailMode
          ? mode == 'verifyEmail'
          : (mode == null || mode.isEmpty || mode == 'verifyEmail');
      if (isValidMode) {
        return directCode;
      }
      return null;
    }

    final String? nestedLink = uri.queryParameters['link']?.trim();
    if (nestedLink != null && nestedLink.isNotEmpty) {
      final Uri? nestedUri = Uri.tryParse(nestedLink);
      if (nestedUri != null) {
        final String? nestedCode = _extractCodeFromUri(
          nestedUri,
          requireVerifyEmailMode: requireVerifyEmailMode,
          depth: depth + 1,
        );
        if (nestedCode != null && nestedCode.isNotEmpty) {
          return nestedCode;
        }
      }
    }

    final String fragment = uri.fragment.trim();
    if (fragment.isNotEmpty && fragment.contains('oobCode=')) {
      final int queryIndex = fragment.indexOf('?');
      final String queryPart = queryIndex != -1
          ? fragment.substring(queryIndex + 1)
          : fragment;
      final Uri? fragmentUri = Uri.tryParse('https://placeholder/?$queryPart');
      if (fragmentUri != null) {
        return _extractCodeFromUri(
          fragmentUri,
          requireVerifyEmailMode: requireVerifyEmailMode,
          depth: depth + 1,
        );
      }
    }

    return null;
  }

  String? _extractVerificationCode(String input) {
    final String cleaned = input.replaceAll(RegExp(r'[\r\n]+'), '').trim();
    if (cleaned.isEmpty) return null;

    final Uri? uri = Uri.tryParse(cleaned);
    if (uri != null) {
      final String? extracted = _extractCodeFromUri(
        uri,
        requireVerifyEmailMode: false,
      );
      if (extracted != null && extracted.isNotEmpty) {
        return extracted;
      }
    }

    if (_rawCodePattern.hasMatch(cleaned)) {
      return cleaned;
    }

    return null;
  }

  Future<void> _verifyPastedLink() async {
    if (_isVerifying ||
        _verificationSucceeded ||
        ref.read(authControllerProvider).isLoading) {
      return;
    }

    FocusScope.of(context).unfocus();
    final String input = _linkController.text.trim();

    if (input.isEmpty) {
      GrihoFeedback.showError(
        context,
        'Please paste the email verification link.',
      );
      return;
    }

    final String? code = _extractVerificationCode(input);

    if (code == null || code.isEmpty) {
      GrihoFeedback.showError(
        context,
        'The verification link is invalid. Please copy the complete link from the latest email.',
      );
      return;
    }

    await _verifyEmailCode(code);
  }

  Future<void> _verifyEmailCode(String code) async {
    if (!mounted || _isVerifying || _verificationSucceeded) return;

    setState(() => _isVerifying = true);

    try {
      final bool success = await ref
          .read(authControllerProvider.notifier)
          .handleEmailVerificationCode(code);

      if (!mounted) return;

      if (!success) {
        final String? rawMessage = ref
            .read(authControllerProvider)
            .errorMessage
            ?.trim();
        final String errorMessage = rawMessage != null && rawMessage.isNotEmpty
            ? rawMessage
            : 'Email verification failed. The link may have expired.';
        GrihoFeedback.showError(context, errorMessage);
        return;
      }

      setState(() => _verificationSucceeded = true);

      GrihoFeedback.showSuccess(
        context,
        'Email verified successfully. You can now sign in.',
      );

      await Future<void>.delayed(const Duration(seconds: 2));

      if (!mounted) return;
      context.go(RouteNames.login);
    } catch (error) {
      if (!mounted) return;
      final String message = error.toString();
      GrihoFeedback.showError(
        context,
        message.startsWith('Exception: ') ? message.substring(11) : message,
      );
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isLoading = ref.watch(
      authControllerProvider.select((state) => state.isLoading),
    );
    final bool isBusy = _isVerifying || isLoading;
    final String displayEmail = widget.email.trim();

    return Scaffold(
      appBar: AppBar(title: const Text('Email Verification')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GrihoIconBadge(
                    icon: _verificationSucceeded
                        ? Iconsax.verify
                        : Iconsax.sms_tracking,
                    isSuccess: _verificationSucceeded,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _verificationSucceeded
                        ? 'Email Verified!'
                        : 'Verify Your Email',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _verificationSucceeded
                        ? 'Your email address has been verified. You can now sign in to Griho using your email and password.'
                        : 'We sent an email verification link to your registered email address.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (displayEmail.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      displayEmail,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (!_verificationSucceeded) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        'Open the verification email and click the verification link. If the link does not open Griho automatically, copy the complete link and paste it below.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    GrihoTextField(
                      controller: _linkController,
                      label: 'Verification Link',
                      hint: 'Paste the complete email verification link',
                      prefixIcon: Iconsax.link,
                      enabled: !isBusy,
                      minLines: 2,
                      maxLines: 4,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _verifyPastedLink(),
                    ),
                    const SizedBox(height: 20),
                    GrihoPrimaryButton(
                      label: 'Verify Email',
                      icon: Iconsax.verify,
                      isLoading: isBusy,
                      onPressed: _verifyPastedLink,
                    ),
                    const SizedBox(height: 14),
                    TextButton(
                      onPressed: isBusy
                          ? null
                          : () => context.go(RouteNames.login),
                      child: const Text('Back to Sign In'),
                    ),
                  ] else ...[
                    const SizedBox(height: 24),
                    const GrihoLoadingView(message: 'Returning to sign in...'),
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
