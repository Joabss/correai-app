import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';
import '../../models/shared_challenge.dart';
import 'badge_template_form.dart';

class ChallengeDraftsScreen extends StatefulWidget {
  const ChallengeDraftsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ChallengeDraftsScreen> createState() => _ChallengeDraftsScreenState();
}

class _ChallengeDraftsScreenState extends State<ChallengeDraftsScreen> {
  int _page = 0;
  String? _publishing;

  Future<void> _openForm([SharedChallenge? draft]) async {
    if (draft != null) {
      try {
        draft = await widget.state.repository.challengeDraft(draft.id);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Não foi possível carregar o rascunho: $error'),
            ),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _DraftForm(state: widget.state, draft: draft),
      ),
    );
    if (mounted) widget.state.dataChanged();
  }

  Future<void> _publish(SharedChallenge draft) async {
    try {
      draft = await widget.state.repository.challengeDraft(draft.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Não foi possível carregar o rascunho: $error'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Publicar desafio?'),
        content: SingleChildScrollView(
          child: Text(
            'Confira os dados antes de publicar:\n\n'
            '${draft.name}\n${draft.description}\n'
            'Público: ${draft.audience}'
            '${draft.groupId == null ? '' : ' (${draft.groupId})'}\n'
            'Métrica: ${draft.metric}\nMeta: ${draft.target}\n'
            'Período: ${draft.startDate} a ${draft.endDate}\n'
            'Fuso: ${draft.timeZone}\nModelo de badge: ${draft.badgeTemplateId}\n\n'
            'Após publicado, o desafio não poderá ser editado.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Publicar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _publishing = draft.id);
    try {
      await widget.state.repository.publishChallenge(draft.id);
      if (!mounted) return;
      widget.state.dataChanged();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Desafio publicado.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível publicar: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _publishing = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Meus rascunhos')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _openForm(),
      icon: const Icon(Icons.add),
      label: const Text('Criar desafio'),
    ),
    body: AsyncView<ApiPage<SharedChallenge>>(
      key: ValueKey(_page),
      reloadOn: widget.state,
      load: () => widget.state.repository.challengeDrafts(page: _page),
      builder: (context, data, refresh) => RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            if (data.content.isEmpty) const Text('Nenhum rascunho encontrado.'),
            for (final draft in data.content)
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: Text(draft.name),
                      subtitle: Text(draft.description),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => _openForm(draft),
                          child: const Text('Editar'),
                        ),
                        TextButton(
                          onPressed: _publishing == null
                              ? () => _publish(draft)
                              : null,
                          child: const Text('Publicar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            if (data.totalPages > 1 || data.page > 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: _page > 0 ? () => setState(() => _page--) : null,
                    child: const Text('Anterior'),
                  ),
                  Text('${data.page + 1} / ${data.totalPages}'),
                  TextButton(
                    onPressed: _page + 1 < data.totalPages
                        ? () => setState(() => _page++)
                        : null,
                    child: const Text('Próxima'),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}

class _DraftForm extends StatefulWidget {
  const _DraftForm({required this.state, this.draft});
  final AppState state;
  final SharedChallenge? draft;

  @override
  State<_DraftForm> createState() => _DraftFormState();
}

class _DraftFormState extends State<_DraftForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _target;
  late final TextEditingController _group;
  late String _audience;
  late String _metric;
  late DateTime _start;
  late DateTime _end;
  late String? _badge;
  int _badgePage = 0;
  int _badgeRevision = 0;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    _name = TextEditingController(text: d?.name);
    _description = TextEditingController(text: d?.description);
    _target = TextEditingController(text: d?.target.toString());
    _group = TextEditingController(text: d?.groupId);
    _audience = d?.audience ?? 'FRIENDS';
    _metric = d?.metric ?? 'DISTANCE_KM';
    _start = d == null ? DateTime.now() : DateTime.parse(d.startDate);
    _end = d == null
        ? DateTime.now().add(const Duration(days: 30))
        : DateTime.parse(d.endDate);
    _badge = d?.badgeTemplateId;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _target.dispose();
    _group.dispose();
    super.dispose();
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate(bool start) async {
    final initial = start ? _start : _end;
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(DateTime(2000)) ? initial : DateTime(2000),
      lastDate: initial.isAfter(DateTime(2100, 12, 31))
          ? initial
          : DateTime(2100, 12, 31),
    );
    if (selected != null && mounted) {
      setState(() {
        if (start) {
          _start = selected;
        } else {
          _end = selected;
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_badge == null) {
      setState(() => _error = 'Escolha um modelo de badge.');
      return;
    }
    if (_date(_end).compareTo(_date(_start)) < 0) {
      setState(
        () => _error = 'A data final deve ser igual ou posterior à inicial.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.state.repository.saveChallengeDraft({
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'audience': _audience,
        'groupId': _audience == 'GROUP' ? _group.text.trim() : null,
        'metric': _metric,
        'target': double.parse(_target.text.replaceAll(',', '.')),
        'startDate': _date(_start),
        'endDate': _date(_end),
        'timeZone': widget.draft?.timeZone ?? 'America/Sao_Paulo',
        'badgeTemplateId': _badge,
      }, id: widget.draft?.id);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = 'Não foi possível salvar: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.draft == null ? 'Novo rascunho' : 'Editar rascunho'),
    ),
    body: AsyncView<bool>(
      load: widget.state.repository.isAdmin,
      builder: (context, isAdmin, _) => Form(
        key: _form,
        child: ListView(
          key: const ValueKey('challenge-draft-form'),
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Nome'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Informe o nome.' : null,
            ),
            TextFormField(
              controller: _description,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Descrição'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Informe a descrição.' : null,
            ),
            DropdownButtonFormField<String>(
              initialValue: _audience,
              decoration: const InputDecoration(labelText: 'Público'),
              items: [
                const DropdownMenuItem(
                  value: 'FRIENDS',
                  child: Text('Amizades'),
                ),
                const DropdownMenuItem(value: 'GROUP', child: Text('Grupo')),
                if (isAdmin || _audience == 'GLOBAL')
                  const DropdownMenuItem(
                    value: 'GLOBAL',
                    child: Text('Global'),
                  ),
              ],
              onChanged: (v) => setState(() => _audience = v!),
            ),
            if (_audience == 'GROUP')
              TextFormField(
                controller: _group,
                decoration: const InputDecoration(labelText: 'UUID do grupo'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Informe o UUID do grupo.'
                    : null,
              ),
            DropdownButtonFormField<String>(
              initialValue: _metric,
              decoration: const InputDecoration(labelText: 'Métrica'),
              items: const [
                DropdownMenuItem(
                  value: 'DISTANCE_KM',
                  child: Text('Distância (km)'),
                ),
                DropdownMenuItem(
                  value: 'ACTIVITIES',
                  child: Text('Atividades'),
                ),
              ],
              onChanged: (v) => setState(() => _metric = v!),
            ),
            TextFormField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Meta'),
              validator: (v) {
                final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                if (n == null ||
                    !n.isFinite ||
                    n <= 0 ||
                    (_metric == 'ACTIVITIES' && n != n.truncateToDouble())) {
                  return 'Informe uma meta positiva válida.';
                }
                return null;
              },
            ),
            TextButton(
              onPressed: () => _pickDate(true),
              child: Text('Início: ${_date(_start)}'),
            ),
            TextButton(
              onPressed: () => _pickDate(false),
              child: Text('Fim: ${_date(_end)}'),
            ),
            Text('Fuso: ${widget.draft?.timeZone ?? 'America/Sao_Paulo'}'),
            const SizedBox(height: 12),
            const Text('Modelo de badge'),
            if (isAdmin)
              TextButton.icon(
                onPressed: () async {
                  final created = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => BadgeTemplateForm(state: widget.state),
                    ),
                  );
                  if (created == true && mounted) {
                    setState(() {
                      _badgePage = 0;
                      _badgeRevision++;
                    });
                  }
                },
                icon: const Icon(Icons.add),
                label: const Text('Criar modelo de badge'),
              ),
            AsyncView<ApiPage<BadgeTemplate>>(
              key: ValueKey('$_badgePage:$_badgeRevision'),
              load: () =>
                  widget.state.repository.badgeTemplates(page: _badgePage),
              builder: (context, page, refresh) => Column(
                children: [
                  if (page.content.isEmpty)
                    const Text('Nenhum modelo disponível.'),
                  RadioGroup<String>(
                    groupValue: _badge,
                    onChanged: (value) => setState(() => _badge = value),
                    child: Column(
                      children: [
                        for (final badge in page.content)
                          RadioListTile<String>(
                            title: Text(badge.name),
                            subtitle: Text(badge.description),
                            value: badge.id,
                          ),
                      ],
                    ),
                  ),
                  if (page.totalPages > 1)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: _badgePage > 0
                              ? () => setState(() => _badgePage--)
                              : null,
                          child: const Text('Anterior'),
                        ),
                        Text('${page.page + 1} / ${page.totalPages}'),
                        TextButton(
                          onPressed: _badgePage + 1 < page.totalPages
                              ? () => setState(() => _badgePage++)
                              : null,
                          child: const Text('Próxima'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (_badge != null) Text('Modelo selecionado: $_badge'),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Salvando...' : 'Salvar rascunho'),
            ),
          ],
        ),
      ),
    ),
  );
}
