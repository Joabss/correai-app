import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';
import '../../core/api_client.dart';
import '../../models/models.dart';
import 'profile_photo.dart';

class ProfileEditor extends StatelessWidget {
  const ProfileEditor({super.key, required this.state, this.picker});

  final AppState state;
  final ImagePicker? picker;

  @override
  Widget build(BuildContext context) => AsyncView<UserProfile>(
    load: state.repository.profile,
    builder: (context, profile, _) =>
        _ProfileForm(state: state, profile: profile, picker: picker),
  );
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({required this.state, required this.profile, this.picker});

  final AppState state;
  final UserProfile profile;
  final ImagePicker? picker;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name ?? '');
  late final _email = TextEditingController(text: widget.profile.email ?? '');
  final _password = TextEditingController();
  late bool _anonymous = widget.profile.anonymous;
  late String _savedName = widget.profile.name ?? '';
  late String _savedEmail = widget.profile.email ?? '';
  bool _createAccount = false;
  bool _editing = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final changedEmail = !_anonymous && _email.text.trim() != _savedEmail;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_createAccount) {
        await widget.state.repository.convertAccount(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
        );
        _anonymous = false;
        _createAccount = false;
        _savedEmail = _email.text.trim();
      } else {
        await widget.state.repository.updateProfile(
          name: _name.text.trim(),
          email: _anonymous ? null : _email.text.trim(),
          currentPassword: changedEmail ? _password.text : null,
        );
        if (changedEmail) _savedEmail = _email.text.trim();
      }
      _savedName = _name.text.trim();
      _password.clear();
      widget.state.dataChanged();
      if (mounted) {
        setState(() => _editing = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Dados atualizados.')));
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(
          () => _error = changedEmail && error.statusCode == 401
              ? 'Senha atual incorreta ou sessão expirada.'
              : error.message,
        );
      }
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Não foi possível atualizar os dados.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancelEditing() {
    setState(() {
      _name.text = _savedName;
      _email.text = _savedEmail;
      _password.clear();
      _createAccount = false;
      _editing = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProfilePhoto(
            state: widget.state,
            picker: widget.picker,
            enabled: !_saving,
          ),
          const SizedBox(height: 16),
          Text('Dados pessoais', style: Theme.of(context).textTheme.titleLarge),
          TextFormField(
            controller: _name,
            enabled: _editing && !_saving,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Nome'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Informe seu nome.'
                : null,
          ),
          TextFormField(
            controller: _email,
            enabled: _editing && !_saving && (!_anonymous || _createAccount),
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'E-mail',
              helperText: _anonymous && !_createAccount
                  ? 'Crie uma conta para adicionar um e-mail.'
                  : null,
            ),
            onChanged: (_) => setState(() {}),
            validator: (value) =>
                (!_anonymous || _createAccount) &&
                    (value == null || !value.contains('@'))
                ? 'Informe um e-mail válido.'
                : null,
          ),
          if (_createAccount ||
              (!_anonymous && _email.text.trim() != _savedEmail))
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: _createAccount ? 'Nova senha' : 'Senha atual',
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Informe a senha.';
                if (_createAccount && (value.length < 8 || value.length > 72)) {
                  return 'Use entre 8 e 72 caracteres.';
                }
                return null;
              },
            ),
          if (_anonymous && _editing)
            TextButton(
              onPressed: _saving
                  ? null
                  : () => setState(() {
                      _createAccount = !_createAccount;
                      _password.clear();
                    }),
              child: Text(
                _createAccount
                    ? 'Cancelar criação de conta'
                    : 'Criar conta e preservar atividades',
              ),
            ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 12),
          if (!_editing)
            FilledButton(
              onPressed: _saving ? null : () => setState(() => _editing = true),
              child: const Text('Editar dados pessoais'),
            )
          else ...[
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_createAccount ? 'Criar conta' : 'Salvar dados'),
            ),
            TextButton(
              onPressed: _saving ? null : _cancelEditing,
              child: const Text('Cancelar edição'),
            ),
          ],
        ],
      ),
    );
  }
}
