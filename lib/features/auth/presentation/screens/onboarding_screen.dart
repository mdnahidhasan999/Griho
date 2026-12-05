// noinspection SpellCheckingInspection
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/phone_number_utils.dart';
import '../providers/auth_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  String _completePhoneNumber = '';
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();

    final User? firebaseUser = FirebaseAuth.instance.currentUser;
    _emailController.text = firebaseUser?.email?.trim() ?? '';
    _nameController.text = firebaseUser?.displayName?.trim() ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String _cleanErrorMessage(Object error) {
    if (error is FirebaseAuthException &&
        error.message != null &&
        error.message!.trim().isNotEmpty) {
      return error.message!.trim();
    }
    final String message = error.toString();
    return message.startsWith('Exception: ') ? message.substring(11) : message;
  }

  String _resolveAuthError(String fallback) {
    final String? message = ref
        .read(authControllerProvider)
        .errorMessage
        ?.trim();
    return message != null && message.isNotEmpty ? message : fallback;
  }

  Future<void> _handleBackToSignIn() async {
    if (_isSubmitting || ref.read(authControllerProvider).isLoading) return;
    FocusScope.of(context).unfocus();

    setState(() => _isSubmitting = true);

    try {
      if (FirebaseAuth.instance.currentUser != null) {
        await FirebaseAuth.instance.signOut();
      }
      if (!mounted) return;
      context.go(RouteNames.login);
    } catch (error) {
      if (!mounted) return;
      GrihoFeedback.showError(context, _cleanErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _completeProfile() async {
    if (_isSubmitting || ref.read(authControllerProvider).isLoading) return;
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final String rawPhone = _completePhoneNumber.trim().isNotEmpty
        ? _completePhoneNumber
        : _phoneController.text;
    final String phoneNumber = PhoneNumberUtils.clean(rawPhone);

    if (!PhoneNumberUtils.isValid(phoneNumber)) {
      GrihoFeedback.showError(
        context,
        'Please enter a valid permanent phone number.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      User? firebaseUser = FirebaseAuth.instance.currentUser;

      if (firebaseUser == null) {
        if (!mounted) return;
        GrihoFeedback.showError(
          context,
          'Your session has expired. Please sign in again.',
        );
        context.go(RouteNames.login);
        return;
      }

      final bool usesEmailPassword = firebaseUser.providerData.any(
        (provider) => provider.providerId == 'password',
      );

      if (usesEmailPassword && !firebaseUser.emailVerified) {
        try {
          await firebaseUser.reload();
          firebaseUser = FirebaseAuth.instance.currentUser;
        } catch (_) {
          // Keep current cached user state if reload fails transiently.
        }
      }

      if (firebaseUser == null) {
        if (!mounted) return;
        GrihoFeedback.showError(
          context,
          'Your session has expired. Please sign in again.',
        );
        context.go(RouteNames.login);
        return;
      }

      final String? email = firebaseUser.email?.trim();
      if (email == null || email.isEmpty) {
        if (!mounted) return;
        GrihoFeedback.showError(
          context,
          'Your account does not have an email address. Please sign in again.',
        );
        return;
      }

      if (usesEmailPassword && !firebaseUser.emailVerified) {
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        GrihoFeedback.showError(
          context,
          'Please verify your email address before completing your profile.',
        );
        context.go(RouteNames.login);
        return;
      }

      final user = await ref
          .read(authControllerProvider.notifier)
          .completeUserProfile(
            name: _nameController.text.trim(),
            phoneNumber: phoneNumber,
          );

      if (!mounted) return;

      if (user == null) {
        GrihoFeedback.showError(
          context,
          _resolveAuthError(
            'Unable to complete your profile. Please try again.',
          ),
        );
        return;
      }

      GrihoFeedback.showSuccess(
        context,
        'Your profile has been completed successfully.',
      );

      context.go(RouteNames.roleSelection);
    } catch (error) {
      if (!mounted) return;
      GrihoFeedback.showError(context, _cleanErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isAuthLoading = ref.watch(
      authControllerProvider.select((state) => state.isLoading),
    );
    final bool isLoading = _isSubmitting || isAuthLoading;

    final User? firebaseUser = FirebaseAuth.instance.currentUser;
    final bool emailVerified = firebaseUser?.emailVerified ?? false;

    return PopScope(
      canPop: !isLoading,
      child: Scaffold(
        appBar: AppBar(title: const Text('Complete Your Profile')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const GrihoIconBadge(icon: Iconsax.user_add),
                      const SizedBox(height: 22),
                      Text(
                        'Almost There!',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Complete your profile to continue using Griho. Your account details will be associated with your profile.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 26),
                      GrihoTextField(
                        controller: _nameController,
                        label: 'Full Name',
                        hint: 'Enter your full name',
                        prefixIcon: Iconsax.user,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        textInputAction: TextInputAction.next,
                        enabled: !isLoading,
                        validator: GrihoValidators.name,
                      ),
                      const SizedBox(height: 16),
                      GrihoTextField(
                        controller: _emailController,
                        label: 'Email Address',
                        prefixIcon: Iconsax.sms,
                        readOnly: true,
                        keyboardType: TextInputType.emailAddress,
                        suffixIcon: Icon(
                          emailVerified ? Iconsax.verify : Iconsax.info_circle,
                          size: 20,
                          color: emailVerified
                              ? GrihoColors.emerald
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Your email address is managed by your sign-in provider.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 18),
                      GrihoPhoneField(
                        controller: _phoneController,
                        label: 'Permanent Phone Number',
                        hint: 'Enter your phone number',
                        enabled: !isLoading,
                        onCompleteNumberChanged: (value) {
                          _completePhoneNumber = value;
                        },
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Iconsax.info_circle,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Use your permanent phone number. Griho uses it to identify your profile.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Iconsax.shield_security,
                              color: theme.colorScheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'You do not need to select an account role here. Your access will be determined by your Griho account and any applicable property invitation.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  height: 1.45,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      GrihoPrimaryButton(
                        label: 'Complete Profile',
                        icon: Iconsax.tick_circle,
                        isLoading: isLoading,
                        onPressed: _completeProfile,
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: isLoading ? null : _handleBackToSignIn,
                        child: const Text('Back to Sign In'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
