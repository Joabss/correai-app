import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/repository.dart';
import '../../models/coach.dart';
import '../../models/models.dart';

/// Conversation lives only in memory: leaving the screen starts a new chat.
class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key, required this.state});

  final AppState state;

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _ChatEntry {
  _ChatEntry(this.message, {this.suggestion});

  final CoachMessage message;
  final GoalSuggestion? suggestion;
  bool accepted = false;
  bool accepting = false;
}

class _CoachScreenState extends State<CoachScreen> {
  static const _examples = [
    'Como foi minha semana?',
    'Sugira um desafio para a próxima semana',
    'Como está meu pace?',
  ];

  final _input = TextEditingController();
  final _entries = <_ChatEntry>[];
  bool _sending = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$error')));
  }

  Future<void> _send([String? text]) async {
    final question = (text ?? _input.text).trim();
    if (question.isEmpty || _sending) return;
    final history = [for (final e in _entries) e.message];
    final userEntry = _ChatEntry(CoachMessage(CoachRole.user, question));
    setState(() {
      _entries.add(userEntry);
      _sending = true;
      _input.clear();
    });
    try {
      final reply = await widget.state.repository.askCoach(question, history);
      if (!mounted) return;
      setState(
        () => _entries.add(
          _ChatEntry(
            CoachMessage(CoachRole.assistant, reply.answer),
            suggestion: reply.suggestedGoal,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _entries.remove(userEntry);
        if (_input.text.isEmpty) _input.text = question;
      });
      _showError(e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _accept(_ChatEntry entry) async {
    final goal = entry.suggestion!;
    setState(() => entry.accepting = true);
    try {
      await widget.state.repository.createGoal(
        goal.type,
        goal.period,
        goal.target,
      );
      widget.state.dataChanged();
      if (!mounted) return;
      setState(() => entry.accepted = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Desafio criado! Veja em Desafios.')),
      );
    } catch (e) {
      if (mounted) _showError(e);
    } finally {
      if (mounted) setState(() => entry.accepting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Coach')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _entries.isEmpty && !_sending
                  ? _Intro(examples: _examples, onExample: _send)
                  : ListView(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_sending) const _TypingIndicator(),
                        for (final entry in _entries.reversed)
                          _MessageBubble(
                            entry: entry,
                            onAccept:
                                entry.suggestion == null ||
                                    entry.accepted ||
                                    entry.accepting
                                ? null
                                : () => _accept(entry),
                          ),
                      ],
                    ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Respostas geradas por IA podem conter erros e não substituem '
                'orientação médica.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      enabled: !_sending,
                      maxLength: CorreAiRepository.coachQuestionMaxLength,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Pergunte ao coach',
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Enviar',
                    icon: const Icon(Icons.send),
                    onPressed: _sending ? null : _send,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.examples, required this.onExample});

  final List<String> examples;
  final void Function(String) onExample;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Icon(Icons.psychology_outlined, size: 56),
        const SizedBox(height: 12),
        Text(
          'Pergunte sobre seus treinos. O coach consulta suas estatísticas, '
          'atividades recentes e desafios, e pode sugerir um novo desafio.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final example in examples)
              ActionChip(
                label: Text(example),
                onPressed: () => onExample(example),
              ),
          ],
        ),
      ],
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text('O coach está pensando…'),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.entry, required this.onAccept});

  final _ChatEntry entry;
  final VoidCallback? onAccept;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fromUser = entry.message.role == CoachRole.user;
    final suggestion = entry.suggestion;
    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.85,
        ),
        child: Card(
          color: fromUser
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(entry.message.content),
                if (suggestion != null) ...[
                  const Divider(height: 20),
                  Text(
                    'Sugestão: ${suggestion.type.label} • '
                    '${suggestion.period.label}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text('Objetivo: ${suggestionTargetText(suggestion)}'),
                  const SizedBox(height: 8),
                  if (entry.accepted)
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, color: Colors.green),
                        SizedBox(width: 4),
                        Text('Desafio criado'),
                      ],
                    )
                  else
                    FilledButton.icon(
                      onPressed: onAccept,
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('Criar desafio'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String suggestionTargetText(GoalSuggestion g) => switch (g.type) {
  GoalType.avgPace => 'até ${g.targetPace ?? formatPace(g.target.toInt())} /km',
  GoalType.distanceKm => formatKm(g.target),
  GoalType.activities => '${g.target.toInt()} atividades',
};
