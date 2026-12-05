// noinspection SpellCheckingInspection
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/auth_destination_mapper.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/design_system/design_system.dart';
import '../../domain/entities/auth_result.dart';
import '../controllers/auth_role_resolver.dart';
import '../providers/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final String? invitationId;

  const LoginScreen({super.key, this.invitationId});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _cleanErrorMessage(Object error) {
    final message = error.toString();
    return message.startsWith('Exception: ') ? message.substring(11) : message;
  }

  String _resolveAuthError(String fallback) {
    final message = ref.read(authControllerProvider).errorMessage?.trim();
    return message != null && message.isNotEmpty ? message : fallback;
  }

  Future<void> _handleEmailLogin() async {
    if (_isSubmitting || ref.read(authControllerProvider).isLoading) return;
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final result = await ref
          .read(authControllerProvider.notifier)
          .signInWithEmailAndPassword(
            email: _emailController.text.trim().toLowerCase(),
            password: _passwordController.text,
          );

      if (!mounted) return;

      if (result == null) {
        GrihoFeedback.showError(
          context,
          _resolveAuthError('Unable to sign in. Please try again.'),
        );
        return;
      }

      TextInput.finishAutofillContext();
      _navigateAfterAuthentication(result);
    } catch (error) {
      if (!mounted) return;
      GrihoFeedback.showError(context, _cleanErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isSubmitting || ref.read(authControllerProvider).isLoading) return;
    FocusScope.of(context).unfocus();

    setState(() => _isSubmitting = true);

    try {
      final result = await ref
          .read(authControllerProvider.notifier)
          .signInWithGoogle();

      if (!mounted) return;

      if (result == null) {
        GrihoFeedback.showError(
          context,
          _resolveAuthError('Google Sign-In failed. Please try again.'),
        );
        return;
      }

      _navigateAfterAuthentication(result);
    } catch (error) {
      if (!mounted) return;
      GrihoFeedback.showError(context, _cleanErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _navigateAfterAuthentication(AuthResult result) {
    if (!mounted) return;

    final invitationId = widget.invitationId?.trim();
    if (invitationId != null && invitationId.isNotEmpty) {
      context.go(RouteNames.tenantInvitationPath(invitationId));
      return;
    }

    final user = result.user;
    if (result.isNewUser || user == null) {
      context.go(RouteNames.onboarding);
      return;
    }

    final destination = AuthRoleResolver.resolve(user);
    context.go(AuthDestinationMapper.routeFor(destination));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLoading = ref.watch(
      authControllerProvider.select((state) => state.isLoading),
    );
    final isBusy = _isSubmitting || isLoading;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: GrihoLogo(size: 64),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Welcome to Griho',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sign in to manage your home and property information.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 28),
                      GrihoTextField(
                        controller: _emailController,
                        label: 'Email Address',
                        hint: 'name@example.com',
                        prefixIcon: Iconsax.sms,
                        enabled: !isBusy,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        validator: GrihoValidators.email,
                      ),
                      const SizedBox(height: 16),
                      GrihoPasswordField(
                        controller: _passwordController,
                        label: 'Password',
                        hint: 'Enter your password',
                        enabled: !isBusy,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _handleEmailLogin(),
                        validator: GrihoValidators.requiredPassword,
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: isBusy
                              ? null
                              : () => context.go(RouteNames.forgotPassword),
                          child: const Text('Forgot Password?'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      GrihoPrimaryButton(
                        label: 'Sign In',
                        icon: Iconsax.login,
                        isLoading: isBusy,
                        onPressed: _handleEmailLogin,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'OR',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 24),
                      GrihoSecondaryButton(
                        label: 'Continue with Google',
                        icon: Icons.g_mobiledata_rounded,
                        onPressed: isBusy ? null : _handleGoogleSignIn,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'Don’t have an account?',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: isBusy
                                ? null
                                : () => context.go(RouteNames.createAccount),
                            child: const Text(
                              'Create Account',
                              style: TextStyle(fontWeight: FontWeight.bold),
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
