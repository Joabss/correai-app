import 'package:flutter/material.dart';

import '../../core/app_state.dart';

class BadgeTemplateForm extends StatefulWidget {
  const BadgeTemplateForm({super.key, required this.state});
  final AppState state;

  @override
  State<BadgeTemplateForm> createState() => _BadgeTemplateFormState();
}

class _BadgeTemplateFormState extends State<BadgeTemplateForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _color = TextEditingController(text: '#F57C00');
  String _icon = 'FOOTPRINT';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _color.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.state.repository.createBadgeTemplate(
        name: _name.text.trim(),
        description: _description.text.trim(),
        icon: _icon,
        color: _color.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = 'Não foi possível criar: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Novo modelo de badge')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _name,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Nome'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Informe o nome.'
                : null,
          ),
          TextFormField(
            controller: _description,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'Descrição'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Informe a descrição.'
                : null,
          ),
          DropdownButtonFormField<String>(
            initialValue: _icon,
            decoration: const InputDecoration(labelText: 'Ícone'),
            items: const [
              DropdownMenuItem(value: 'FOOTPRINT', child: Text('Pegada')),
              DropdownMenuItem(value: 'FIVE_K', child: Text('5K')),
            ],
            onChanged: _saving
                ? null
                : (value) => setState(() => _icon = value!),
          ),
          TextFormField(
            controller: _color,
            decoration: const InputDecoration(
              labelText: 'Cor hexadecimal',
              helperText: 'Formato #RRGGBB',
            ),
            validator: (value) =>
                RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value?.trim() ?? '')
                ? null
                : 'Informe uma cor no formato #RRGGBB.',
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Salvando...' : 'Criar modelo'),
          ),
        ],
      ),
    ),
  );
}
