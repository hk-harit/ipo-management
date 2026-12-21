import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../state/session.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _server;
  final _email = TextEditingController(text: devEmail);
  final _password = TextEditingController(text: devPassword);
  bool _hide = true;
  bool _showServer = devServer.isNotEmpty;
  String? _error;

  @override
  void initState() {
    super.initState();
    _server = TextEditingController(text: devServer.isNotEmpty ? devServer : context.read<Session>().server);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _error = null);
    try {
      await context.read<Session>().signIn(_server.text, _email.text, _password.text);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [AppColors.brand, Color(0xFF7C3AED)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Icon(Icons.trending_up_rounded, color: Colors.white, size: 38),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text('IPO Manager', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  const SizedBox(height: 6),
                  const Text('Sign in to your books', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 28),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your email' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: _hide,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(onPressed: () => setState(() => _hide = !_hide), icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined)),
                    ),
                    validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  if (_showServer) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _server,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(labelText: 'Server address', prefixIcon: Icon(Icons.dns_outlined), helperText: 'Example: https://ipo.hotelbilling.in or http://192.168.1.5:8000'),
                      validator: (v) => RegExp(r'^https?://[^/\s]+').hasMatch((v ?? '').trim()) ? null : 'Must look like http://192.168.29.240:8000',
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.bad.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                      child: Text(_error!, style: const TextStyle(color: AppColors.bad, fontWeight: FontWeight.w600)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  BusyButton(label: 'Sign in', onPressed: _submit),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => setState(() => _showServer = !_showServer),
                    child: Text(_showServer ? 'Hide server address' : 'Change server address'),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
