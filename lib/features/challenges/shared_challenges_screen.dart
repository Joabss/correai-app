import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/app_state.dart';
import '../../core/async_view.dart';
import '../../core/repository.dart';
import '../../models/shared_challenge.dart';
import 'challenge_drafts_screen.dart';
import 'community_screen.dart';

class SharedChallengesScreen extends StatelessWidget {
  const SharedChallengesScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Desafios compartilhados'),
        actions: [
          IconButton(
            tooltip: 'Comunidade',
            icon: const Icon(Icons.people_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CommunityScreen(state: state),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Meus rascunhos',
            icon: const Icon(Icons.edit_note),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ChallengeDraftsScreen(state: state),
              ),
            ),
          ),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Desafios'),
            Tab(text: 'Minhas badges'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _ChallengesPage(state: state),
          _BadgesPage(state: state),
        ],
      ),
    ),
  );
}

class _ChallengesPage extends StatefulWidget {
  const _ChallengesPage({required this.state});
  final AppState state;

  @override
  State<_ChallengesPage> createState() => _ChallengesPageState();
}

class _ChallengesPageState extends State<_ChallengesPage> {
  int _page = 0;

  @override
  Widget build(BuildContext context) => AsyncView<ApiPage<SharedChallenge>>(
    key: ValueKey(_page),
    reloadOn: widget.state,
    load: () => widget.state.repository.sharedChallenges(page: _page),
    builder: (context, data, refresh) => RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (data.content.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nenhum desafio compartilhado disponível.'),
            ),
          for (final challenge in data.content)
            Card(
              child: ListTile(
                title: Text(challenge.name),
                subtitle: Text(
                  '${challenge.description}\n'
                  '${challenge.startDate} a ${challenge.endDate} • ${challenge.timeZone}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _ChallengeDetailScreen(
                        state: widget.state,
                        id: challenge.id,
                      ),
                    ),
                  );
                  if (context.mounted) refresh();
                },
              ),
            ),
          _PageControls(
            page: data.page,
            totalPages: data.totalPages,
            onPage: (page) => setState(() => _page = page),
          ),
        ],
      ),
    ),
  );
}

class _ChallengeDetailScreen extends StatefulWidget {
  const _ChallengeDetailScreen({required this.state, required this.id});
  final AppState state;
  final String id;

  @override
  State<_ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<_ChallengeDetailScreen> {
  bool _joining = false;

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      await widget.state.repository.joinSharedChallenge(widget.id);
      if (!mounted) return;
      widget.state.dataChanged();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Adesão realizada.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível aderir: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Desafio')),
    body: AsyncView<ChallengeDetails>(
      reloadOn: widget.state,
      load: () => widget.state.repository.sharedChallenge(widget.id),
      builder: (context, details, refresh) {
        final challenge = details.challenge;
        final unit = challenge.metric == 'ACTIVITIES' ? 'atividades' : 'km';
        final audience = switch (challenge.audience) {
          'GLOBAL' => 'Global',
          'FRIENDS' => 'Amizades',
          'GROUP' => 'Grupo',
          _ => challenge.audience,
        };
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              challenge.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(challenge.description),
            const SizedBox(height: 12),
            Text('Público: $audience'),
            Text('Meta: ${challenge.target} $unit'),
            Text('Período: ${challenge.startDate} a ${challenge.endDate}'),
            Text('Fuso: ${challenge.timeZone}'),
            const SizedBox(height: 16),
            if (details.current == null) ...[
              const Text('É necessário aderir durante o período do desafio.'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _joining ? null : _join,
                child: Text(_joining ? 'Aderindo...' : 'Aderir'),
              ),
            ] else ...[
              Text('Seu progresso: ${details.current} $unit'),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (details.current! / challenge.target).clamp(0.0, 1.0),
                semanticsLabel: 'Progresso no desafio',
              ),
              if (details.achievedAt != null)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Badge conquistada!'),
                ),
            ],
          ],
        );
      },
    ),
  );
}

class _BadgesPage extends StatefulWidget {
  const _BadgesPage({required this.state});
  final AppState state;

  @override
  State<_BadgesPage> createState() => _BadgesPageState();
}

class _BadgesPageState extends State<_BadgesPage> {
  int _page = 0;

  @override
  Widget build(BuildContext context) => AsyncView<ApiPage<ChallengeBadge>>(
    key: ValueKey(_page),
    reloadOn: widget.state,
    load: () => widget.state.repository.challengeBadges(page: _page),
    builder: (context, data, refresh) => RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (data.content.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Você ainda não conquistou badges de desafios.'),
            ),
          for (final badge in data.content)
            Card(
              child: ListTile(
                leading: _BadgeImage(
                  repository: widget.state.repository,
                  id: badge.id,
                ),
                title: Text(badge.name),
                subtitle: Text(badge.description),
              ),
            ),
          _PageControls(
            page: data.page,
            totalPages: data.totalPages,
            onPage: (page) => setState(() => _page = page),
          ),
        ],
      ),
    ),
  );
}

class _BadgeImage extends StatefulWidget {
  const _BadgeImage({required this.repository, required this.id});
  final CorreAiRepository repository;
  final String id;

  @override
  State<_BadgeImage> createState() => _BadgeImageState();
}

class _BadgeImageState extends State<_BadgeImage> {
  late Future<Uint8List> _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _BadgeImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.repository != widget.repository) {
      _load();
    }
  }

  void _load() => _image = widget.repository.challengeBadgeImage(widget.id);

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _image,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return IconButton(
          tooltip: 'Imagem indisponível. Tentar novamente',
          onPressed: () => setState(_load),
          icon: const Icon(Icons.broken_image_outlined),
        );
      }
      if (!snapshot.hasData) {
        return const SizedBox(
          width: 48,
          height: 48,
          child: CircularProgressIndicator(),
        );
      }
      return Semantics(
        label: 'Imagem da badge',
        child: SvgPicture.memory(snapshot.data!, width: 48, height: 48),
      );
    },
  );
}

class _PageControls extends StatelessWidget {
  const _PageControls({
    required this.page,
    required this.totalPages,
    required this.onPage,
  });
  final int page;
  final int totalPages;
  final void Function(int) onPage;

  @override
  Widget build(BuildContext context) {
    if (totalPages <= 1 && page == 0) return const SizedBox.shrink();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton(
          onPressed: page > 0 ? () => onPage(page - 1) : null,
          child: const Text('Anterior'),
        ),
        Text('${page + 1} / $totalPages'),
        TextButton(
          onPressed: page + 1 < totalPages ? () => onPage(page + 1) : null,
          child: const Text('Próxima'),
        ),
      ],
    );
  }
}
