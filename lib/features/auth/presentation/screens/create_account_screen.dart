// noinspection SpellCheckingInspection
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/phone_number_utils.dart';
import '../providers/auth_controller.dart';

class CreateAccountScreen extends ConsumerStatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  ConsumerState<CreateAccountScreen> createState() =>
      _CreateAccountScreenState();
}

class _CreateAccountScreenState extends ConsumerState<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String _completePhoneNumber = '';

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    if (ref.read(authControllerProvider).isLoading) return;
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final phoneNumber = PhoneNumberUtils.clean(_completePhoneNumber);

    if (!PhoneNumberUtils.isValid(phoneNumber)) {
      GrihoFeedback.showError(
        context,
        'Please enter a valid international phone number.',
      );
      return;
    }

    final normalizedEmail = _emailController.text.trim().toLowerCase();

    final success = await ref
        .read(authControllerProvider.notifier)
        .createAccountWithEmailAndPassword(
          name: _nameController.text.trim(),
          phoneNumber: phoneNumber,
          email: normalizedEmail,
          password: _passwordController.text,
        );

    if (!mounted) return;

    if (!success) {
      final message = ref.read(authControllerProvider).errorMessage;
      GrihoFeedback.showError(
        context,
        message?.isNotEmpty == true
            ? message!
            : 'Unable to create your account. Please try again.',
      );
      return;
    }

    GrihoFeedback.showSuccess(context, 'Account created successfully.');
    context.go(RouteNames.linkWaiting, extra: normalizedEmail);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(title: const Text('Create Account')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Deep Teal Hero Header
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: const LinearGradient(
                            colors: [GrihoColors.deepTeal, Color(0xFF064C50)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: GrihoColors.deepTeal.withValues(
                                alpha: 0.2,
                              ),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            Positioned(
                              right: -20,
                              top: -20,
                              child: Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: GrihoColors.emerald.withValues(
                                    alpha: 0.22,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(
                                      Iconsax.user_add,
                                      color: GrihoColors.softMint,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Create Your Griho Account',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          'Enter your personal and login details to get started.',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: GrihoColors.mintWhisper,
                                                height: 1.35,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Account Details Card
                      GrihoSectionCard(
                        title: 'Account Details',
                        subtitle:
                            'Your phone and email will be used for verification',
                        icon: Iconsax.personalcard,
                        children: [
                          GrihoTextField(
                            controller: _nameController,
                            label: 'Full Name',
                            hint: 'Enter your full name',
                            prefixIcon: Iconsax.user,
                            enabled: !authState.isLoading,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            validator: GrihoValidators.name,
                          ),
                          const SizedBox(height: 16),
                          GrihoPhoneField(
                            controller: _phoneController,
                            enabled: !authState.isLoading,
                            onCompleteNumberChanged: (value) {
                              _completePhoneNumber = value;
                            },
                          ),
                          const SizedBox(height: 12),
                          GrihoTextField(
                            controller: _emailController,
                            label: 'Email Address',
                            hint: 'e.g. name@example.com',
                            prefixIcon: Iconsax.sms,
                            enabled: !authState.isLoading,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            validator: GrihoValidators.email,
                          ),
                          const SizedBox(height: 16),
                          GrihoPasswordField(
                            controller: _passwordController,
                            label: 'Password',
                            hint: 'At least 6 characters',
                            enabled: !authState.isLoading,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newPassword],
                            validator: GrihoValidators.newPassword,
                          ),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _passwordController,
                            builder: (context, value, _) {
                              if (value.text.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: _PasswordStrengthBar(
                                  password: value.text,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          GrihoPasswordField(
                            controller: _confirmPasswordController,
                            label: 'Confirm Password',
                            hint: 'Re-enter your password',
                            prefixIcon: Iconsax.lock_1,
                            enabled: !authState.isLoading,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.newPassword],
                            onFieldSubmitted: (_) => _createAccount(),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please confirm your password.';
                              }
                              if (value != _passwordController.text) {
                                return 'The passwords do not match.';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      GrihoPrimaryButton(
                        label: authState.isLoading
                            ? 'Creating Account...'
                            : 'Create Account',
                        icon: Iconsax.user_tick,
                        isLoading: authState.isLoading,
                        onPressed: _createAccount,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Already have an account?',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextButton(
                            onPressed: authState.isLoading
                                ? null
                                : () => context.go(RouteNames.login),
                            child: const Text(
                              'Sign In',
                              style: TextStyle(
                                color: GrihoColors.emerald,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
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

class _PasswordStrengthBar extends StatelessWidget {
  const _PasswordStrengthBar({required this.password});

  final String password;

  int _score() {
    if (password.length < 6) return 1;
    var score = 1;
    if (password.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'\d').hasMatch(password) ||
        RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) {
      score++;
    }
    return score.clamp(1, 3);
  }

  @override
  Widget build(BuildContext context) {
    final level = _score();
    final (label, color) = switch (level) {
      1 => ('Weak', GrihoColors.error),
      2 => ('Fair', GrihoColors.warning),
      _ => ('Strong', GrihoColors.emerald),
    };

    return Row(
      children: [
        for (var i = 1; i <= 3; i++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 4,
              decoration: BoxDecoration(
                color: i <= level
                    ? color
                    : Theme.of(
                        context,
                      ).colorScheme.outlineVariant.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          if (i < 3) const SizedBox(width: 6),
        ],
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}
