import 'package:material_ui/material_ui.dart';
import '../data/attenix_repository.dart';
import '../models/attenix_models.dart';
import '../theme/attenix_theme.dart';

class SignInScreen extends StatefulWidget {
  final AttenixController controller;
  const SignInScreen({super.key, required this.controller});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _idCtrl = TextEditingController(text: 'Super admin');
  final _pwCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _idCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await widget.controller.signInWithCredentials(
      _idCtrl.text,
      _pwCtrl.text,
      UserRole.superAdmin,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err;
    });
  }

  void _showForgotDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Account recovery'),
        content: const Text(
          'Password resets are managed by your Super Admin or institutional recovery process. Public self-registration is disabled.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: c.toggleLanguage,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.translate_rounded, size: 16),
                        label: Text(c.language.name == 'en' ? 'தமிழ்' : 'English'),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: s.theme,
                        onPressed: c.toggleTheme,
                        icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Image.asset(
                      isDark ? 'assets/images/attenix_logo_dark.png' : 'assets/images/attenix_logo_light.png',
                      height: 64,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s.institutionName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(s.signInTitle, style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 16),
                          if (_error != null)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AttenixColors.absentBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AttenixColors.absent.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                _error!,
                                style: const TextStyle(color: AttenixColors.absent, fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                          TextField(
                            controller: _idCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: s.identifierHint,
                              prefixIcon: const Icon(Icons.badge_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _pwCtrl,
                            obscureText: _obscure,
                            onSubmitted: (_) => _loading ? null : _submit(),
                            decoration: InputDecoration(
                              labelText: s.passwordHint,
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                tooltip: _obscure ? 'Show password' : 'Hide password',
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _showForgotDialog,
                              child: Text(s.forgotPassword),
                            ),
                          ),
                          const SizedBox(height: 4),
                          ElevatedButton(
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Text(s.signIn),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.noPublicReg,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Connected to attenix.onrender.com · Asia/Kolkata',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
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
