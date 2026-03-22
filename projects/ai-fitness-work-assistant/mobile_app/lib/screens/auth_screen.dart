import 'package:flutter/material.dart';

import '../state/app_state.dart';

class AuthScreen extends StatefulWidget {
  final AppState state;
  const AuthScreen({super.key, required this.state});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111017),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  Text(
                    'Welcome back',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'AFWA • Focus like a pro',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 24),
                  TabBar(
                    controller: _tabs,
                    tabs: const [
                      Tab(text: 'Log In'),
                      Tab(text: 'Sign Up'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: TabBarView(
                      controller: _tabs,
                      children: [
                        _LoginForm(state: widget.state),
                        _SignupForm(state: widget.state),
                      ],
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

class _LoginForm extends StatefulWidget {
  final AppState state;
  const _LoginForm({required this.state});

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String error = '';
  bool loading = false;

  Future<void> _submit() async {
    setState(() {
      error = '';
      loading = true;
    });
    try {
      await widget.state.login(_email.text.trim(), _password.text.trim());
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        TextField(
          controller: _email,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          decoration: const InputDecoration(labelText: 'Password'),
          obscureText: true,
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: loading ? null : _submit,
          child: Text(loading ? 'Signing in...' : 'Log In'),
        ),
        if (error.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(error, style: const TextStyle(color: Colors.red)),
        ],
      ],
    );
  }
}

class _SignupForm extends StatefulWidget {
  final AppState state;
  const _SignupForm({required this.state});

  @override
  State<_SignupForm> createState() => _SignupFormState();
}

class _SignupFormState extends State<_SignupForm> {
  final _displayName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String error = '';
  bool loading = false;

  Future<void> _submit() async {
    if (_password.text != _confirm.text) {
      setState(() => error = 'Passwords do not match.');
      return;
    }
    setState(() {
      error = '';
      loading = true;
    });
    try {
      await widget.state.register(
        _email.text.trim(),
        _password.text.trim(),
        displayName: _displayName.text.trim().isEmpty
            ? null
            : _displayName.text.trim(),
      );
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        TextField(
          controller: _displayName,
          decoration: const InputDecoration(
            labelText: 'Display Name (optional)',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          decoration: const InputDecoration(labelText: 'Password'),
          obscureText: true,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirm,
          decoration: const InputDecoration(labelText: 'Confirm Password'),
          obscureText: true,
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: loading ? null : _submit,
          child: Text(loading ? 'Creating...' : 'Create account'),
        ),
        if (error.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(error, style: const TextStyle(color: Colors.red)),
        ],
      ],
    );
  }
}
