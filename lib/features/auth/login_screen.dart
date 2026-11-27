import 'package:flutter/material.dart';

import '../../core/api_client.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.api,
    required this.onAuthenticated,
    this.previousSessionExpired = false,
  });

  final ApiClient api;
  final VoidCallback onAuthenticated;
  final bool previousSessionExpired;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _registering = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool anonymous}) async {
    if (!anonymous && !_form.currentState!.validate()) return;
    if (widget.previousSessionExpired) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Substituir sessão expirada?'),
          content: const Text(
            'Os dados da sessão anterior não serão transferidos. '
            'Se ela era anônima e não foi convertida em conta, você pode perder o acesso a esses dados.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (anonymous) {
        await widget.api.loginAnonymous();
      } else if (_registering) {
        await widget.api.register(
          _name.text.trim(),
          _email.text.trim(),
          _password.text,
        );
      } else {
        await widget.api.login(_email.text.trim(), _password.text);
      }
      if (mounted) widget.onAuthenticated();
    } on ApiException catch (error) {
      if (mounted) {
        setState(
          () => _error = _registering && error.statusCode == 409
              ? 'Este e-mail já está cadastrado. Tente entrar.'
              : !anonymous && !_registering && error.statusCode == 401
              ? 'E-mail ou senha inválidos.'
              : error.message,
        );
      }
    } on Exception {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível salvar a sessão no aparelho.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _switchMode() {
    final email = _email.text;
    setState(() {
      _registering = !_registering;
      _password.clear();
      _confirmPassword.clear();
      _error = null;
      _form.currentState?.reset();
      _email.text = email;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('CorreAI')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Form(
            key: _form,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _registering ? 'Cadastrar usuário' : 'Entrar',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if (widget.previousSessionExpired)
                      const Text(
                        'A sessão anterior expirou e não pôde ser renovada.',
                      ),
                    const SizedBox(height: 24),
                    if (_registering)
                      TextFormField(
                        controller: _name,
                        maxLength: 100,
                        autofillHints: const [AutofillHints.name],
                        decoration: const InputDecoration(labelText: 'Nome'),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Informe seu nome.'
                            : null,
                      ),
                    TextFormField(
                      controller: _email,
                      maxLength: _registering ? 254 : null,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'E-mail'),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Informe seu e-mail.';
                        }
                        if (_registering && !value.trim().contains('@')) {
                          return 'Informe um e-mail válido.';
                        }
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: [
                        _registering
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      decoration: const InputDecoration(labelText: 'Senha'),
                      validator: (value) {
                        if (value == null ||
                            value.isEmpty ||
                            (_registering && value.trim().isEmpty)) {
                          return 'Informe sua senha.';
                        }
                        if (_registering &&
                            (value.length < 8 || value.length > 72)) {
                          return 'Use entre 8 e 72 caracteres.';
                        }
                        return null;
                      },
                    ),
                    if (_registering)
                      TextFormField(
                        controller: _confirmPassword,
                        obscureText: true,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: const InputDecoration(
                          labelText: 'Confirmar senha',
                        ),
                        validator: (value) => value != _password.text
                            ? 'As senhas não coincidem.'
                            : value == null || value.isEmpty
                            ? 'Confirme sua senha.'
                            : null,
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _loading
                          ? null
                          : () => _submit(anonymous: false),
                      child: Text(
                        _loading
                            ? 'Aguarde...'
                            : _registering
                            ? 'Cadastrar'
                            : 'Entrar',
                      ),
                    ),
                    if (!_registering)
                      OutlinedButton(
                        onPressed: _loading
                            ? null
                            : () => _submit(anonymous: true),
                        child: const Text('Entrar anonimamente'),
                      ),
                    TextButton(
                      onPressed: _loading ? null : _switchMode,
                      child: Text(
                        _registering
                            ? 'Voltar para login'
                            : 'Cadastrar usuário',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
