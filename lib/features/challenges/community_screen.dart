import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';
import '../../models/community.dart';
import '../../models/shared_challenge.dart';

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Comunidade'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Grupos'),
            Tab(text: 'Amizades'),
            Tab(text: 'Bloqueios'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _Groups(state: state),
          _Friends(state: state),
          _Blocks(state: state),
        ],
      ),
    ),
  );
}

Future<String?> _askText(BuildContext context, String title, String label) =>
    showDialog<String>(
      context: context,
      builder: (context) => _TextDialog(title: title, label: label),
    );

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.label});
  final String title;
  final String label;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      decoration: InputDecoration(labelText: widget.label),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text.trim()),
        child: const Text('Confirmar'),
      ),
    ],
  );
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    ) ??
    false;

class _Groups extends StatefulWidget {
  const _Groups({required this.state});
  final AppState state;
  @override
  State<_Groups> createState() => _GroupsState();
}

class _GroupsState extends State<_Groups> {
  final _query = TextEditingController();
  String? _search;
  int _page = 0;
  bool _busy = false;
  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<bool> _act(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      widget.state.dataChanged();
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final name = await _askText(context, 'Criar grupo', 'Nome do grupo');
    if (!mounted || name == null) return;
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Informe o nome do grupo.')));
      return;
    }
    final created = await _act(() => widget.state.repository.createGroup(name));
    if (!mounted || !created) return;
    setState(() {
      _query.text = name;
      _search = name;
      _page = 0;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _query,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Pesquisar grupos',
                  counterText: '',
                ),
              ),
            ),
            IconButton(
              tooltip: 'Pesquisar',
              icon: const Icon(Icons.search),
              onPressed: () {
                final search = _query.text.trim();
                if (search.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Informe um nome para pesquisar.'),
                    ),
                  );
                  return;
                }
                setState(() {
                  _search = search;
                  _page = 0;
                });
              },
            ),
            IconButton(
              tooltip: 'Criar grupo',
              icon: const Icon(Icons.add),
              onPressed: _busy ? null : _create,
            ),
          ],
        ),
      ),
      Expanded(
        child: _search == null
            ? const Center(child: Text('Pesquise um grupo pelo nome.'))
            : AsyncView<ApiPage<CommunityGroup>>(
                key: ValueKey('$_search/$_page'),
                reloadOn: widget.state,
                load: () =>
                    widget.state.repository.searchGroups(_search!, page: _page),
                builder: (context, data, refresh) => RefreshIndicator(
                  onRefresh: refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      if (data.content.isEmpty)
                        const ListTile(title: Text('Nenhum grupo encontrado.')),
                      for (final group in data.content)
                        ListTile(
                          title: Text(group.name),
                          subtitle: SelectableText('UUID: ${group.id}'),
                          trailing: TextButton(
                            onPressed: _busy
                                ? null
                                : () async {
                                    if (group.member &&
                                        !await _confirm(
                                          context,
                                          'Sair do grupo?',
                                          'Você perderá acesso aos desafios deste grupo; badges conquistadas permanecem.',
                                        )) {
                                      return;
                                    }
                                    if (!mounted) return;
                                    await _act(
                                      () => group.member
                                          ? widget.state.repository.leaveGroup(
                                              group.id,
                                            )
                                          : widget.state.repository.joinGroup(
                                              group.id,
                                            ),
                                    );
                                  },
                            child: Text(group.member ? 'Sair' : 'Entrar'),
                          ),
                        ),
                      _Pages(
                        page: data.page,
                        total: data.totalPages,
                        change: (p) => setState(() => _page = p),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    ],
  );
}

class _Friends extends StatefulWidget {
  const _Friends({required this.state});
  final AppState state;
  @override
  State<_Friends> createState() => _FriendsState();
}

class _FriendsState extends State<_Friends> {
  int _page = 0;
  bool _busy = false;

  Future<void> _act(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      widget.state.dataChanged();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request() async {
    final id = await _askText(context, 'Solicitar amizade', 'UUID do usuário');
    if (!mounted || id == null) return;
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o UUID do usuário.')),
      );
      return;
    }
    await _act(() => widget.state.repository.requestFriendship(id));
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AsyncView<String>(
        load: widget.state.repository.currentUserId,
        builder: (context, id, refresh) => ListTile(
          title: const Text('Seu UUID'),
          subtitle: SelectableText(id),
          trailing: IconButton(
            tooltip: 'Copiar UUID',
            icon: const Icon(Icons.copy),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: id));
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('UUID copiado.')));
              }
            },
          ),
        ),
      ),
      TextButton.icon(
        onPressed: _busy ? null : _request,
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Solicitar amizade por UUID'),
      ),
      Expanded(
        child: AsyncView<ApiPage<Friendship>>(
          key: ValueKey(_page),
          reloadOn: widget.state,
          load: () => widget.state.repository.friendships(page: _page),
          builder: (context, data, refresh) => RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (data.content.isEmpty)
                  const ListTile(
                    title: Text('Nenhuma amizade ou solicitação.'),
                  ),
                for (final friend in data.content)
                  ListTile(
                    title: SelectableText(friend.userId),
                    subtitle: Text(
                      friend.state == 'ACCEPTED'
                          ? 'Amizade aceita'
                          : friend.incoming
                          ? 'Solicitação recebida'
                          : 'Solicitação enviada',
                    ),
                    trailing: PopupMenuButton<String>(
                      enabled: !_busy,
                      onSelected: (action) async {
                        if (action == 'accept') {
                          await _act(
                            () => widget.state.repository.acceptFriendship(
                              friend.userId,
                            ),
                          );
                        } else {
                          final ok = await _confirm(
                            context,
                            action == 'block'
                                ? 'Bloquear usuário?'
                                : 'Remover amizade?',
                            'O acesso aos desafios compartilhados será perdido; badges já conquistadas permanecem.',
                          );
                          if (!ok || !mounted) return;
                          await _act(
                            () => action == 'block'
                                ? widget.state.repository.blockUser(
                                    friend.userId,
                                  )
                                : widget.state.repository.removeFriendship(
                                    friend.userId,
                                  ),
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        if (friend.state == 'PENDING' && friend.incoming)
                          const PopupMenuItem(
                            value: 'accept',
                            child: Text('Aceitar'),
                          ),
                        const PopupMenuItem(
                          value: 'remove',
                          child: Text('Remover ou cancelar'),
                        ),
                        const PopupMenuItem(
                          value: 'block',
                          child: Text('Bloquear'),
                        ),
                      ],
                    ),
                  ),
                _Pages(
                  page: data.page,
                  total: data.totalPages,
                  change: (p) => setState(() => _page = p),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

class _Blocks extends StatefulWidget {
  const _Blocks({required this.state});
  final AppState state;
  @override
  State<_Blocks> createState() => _BlocksState();
}

class _BlocksState extends State<_Blocks> {
  int _page = 0;
  bool _busy = false;

  Future<void> _act(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      widget.state.dataChanged();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _block() async {
    final id = await _askText(context, 'Bloquear usuário', 'UUID do usuário');
    if (!mounted || id == null) return;
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o UUID do usuário.')),
      );
      return;
    }
    final confirmed = await _confirm(
      context,
      'Bloquear usuário?',
      'O acesso aos desafios compartilhados será afetado; badges conquistadas permanecem.',
    );
    if (!mounted || !confirmed) return;
    await _act(() => widget.state.repository.blockUser(id));
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextButton.icon(
        onPressed: _busy ? null : _block,
        icon: const Icon(Icons.block),
        label: const Text('Bloquear por UUID'),
      ),
      Expanded(
        child: AsyncView<ApiPage<String>>(
          key: ValueKey(_page),
          reloadOn: widget.state,
          load: () => widget.state.repository.blockedUsers(page: _page),
          builder: (context, data, refresh) => RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (data.content.isEmpty)
                  const ListTile(title: Text('Nenhum usuário bloqueado.')),
                for (final id in data.content)
                  ListTile(
                    title: SelectableText(id),
                    trailing: TextButton(
                      onPressed: _busy
                          ? null
                          : () => _act(
                              () => widget.state.repository.unblockUser(id),
                            ),
                      child: const Text('Desbloquear'),
                    ),
                  ),
                _Pages(
                  page: data.page,
                  total: data.totalPages,
                  change: (p) => setState(() => _page = p),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

class _Pages extends StatelessWidget {
  const _Pages({required this.page, required this.total, required this.change});
  final int page;
  final int total;
  final void Function(int) change;
  @override
  Widget build(BuildContext context) => total <= 1 && page == 0
      ? const SizedBox.shrink()
      : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: page > 0 ? () => change(page - 1) : null,
              child: const Text('Anterior'),
            ),
            Text('${page + 1} / $total'),
            TextButton(
              onPressed: page + 1 < total ? () => change(page + 1) : null,
              child: const Text('Próxima'),
            ),
          ],
        );
}
