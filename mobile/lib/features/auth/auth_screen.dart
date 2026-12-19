import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/repositories/smart_masjid_repository.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _isRegister = false;
  bool _busy = false;
  String? _error;
  String? _info;
  String? _pendingConfirmEmail;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
      _pendingConfirmEmail = null;
    });
    try {
      final notifier = ref.read(appSessionProvider.notifier);
      if (_isRegister) {
        await notifier.register(
          _nameCtrl.text,
          _emailCtrl.text,
          _passCtrl.text,
        );
      } else {
        await notifier.signIn(_emailCtrl.text, _passCtrl.text);
      }
    } on EmailConfirmationRequiredException catch (e) {
      setState(() {
        _info = e.message;
        _pendingConfirmEmail = e.email;
        _isRegister = false;
      });
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendEmail() async {
    final email = _pendingConfirmEmail ?? _emailCtrl.text.trim();
    if (email.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(appSessionProvider.notifier)
          .resendConfirmationEmail(email);
      if (mounted) {
        setState(() {
          _info =
              'Confirmation link re-sent to $email. Please check Inbox & Spam.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              ref.read(appSessionProvider.notifier).enterGuestMode(),
        ),
        title: const Text('Account'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(
                            Icons.mosque_rounded,
                            size: 40,
                            color: AppColors.primarySage,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Smart Masjid Network',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Sign in to save followed mosques & receive Jamaat reminders.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 18),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                value: false,
                                label: Text('Sign In'),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text('Create Account'),
                              ),
                            ],
                            selected: {_isRegister},
                            onSelectionChanged: (s) => setState(() {
                              _isRegister = s.first;
                              _error = null;
                              _info = null;
                            }),
                          ),
                          const SizedBox(height: 16),
                          if (_isRegister) ...[
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Your Name',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email Address',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Password (min 6 characters)',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                          ),
                          if (_info != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.softContainer,
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: AppColors.softBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    _info!,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (_pendingConfirmEmail != null) ...[
                                    const SizedBox(height: 8),
                                    OutlinedButton(
                                      onPressed: _busy ? null : _resendEmail,
                                      child: const Text(
                                        'Resend Confirmation Email',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.unlistedBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: AppColors.unlistedRed,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _isRegister ? 'Create Account' : 'Sign In',
                                  ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => ref
                                .read(appSessionProvider.notifier)
                                .enterGuestMode(),
                            child: const Text('Skip & Browse Mosques'),
                          ),
                        ],
                      ),
                    ),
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
