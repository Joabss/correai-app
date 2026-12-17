import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api_client.dart';
import 'core/app_state.dart';
import 'core/async_view.dart';
import 'core/repository.dart';
import 'features/achievements/achievements_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/coach/coach_screen.dart';
import 'features/goals/goals_screen.dart';
import 'features/history/history_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profile/profile_editor.dart';
import 'features/track/track_controller.dart';
import 'features/track/track_screen.dart';

void main() {
  runApp(CorreAiApp(api: ApiClient()));
}

class CorreAiApp extends StatefulWidget {
  const CorreAiApp({super.key, required this.api});

  final ApiClient api;

  @override
  State<CorreAiApp> createState() => _CorreAiAppState();
}

class _CorreAiAppState extends State<CorreAiApp> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _vibrantTheme = false;
  bool _sessionExpired = false;
  late final AppState _state = AppState(CorreAiRepository(widget.api));

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('theme_mode');
    final theme = ThemeMode.values.where((mode) => mode.name == saved);
    if (mounted) {
      setState(() {
        if (theme.isNotEmpty) _themeMode = theme.first;
        _vibrantTheme = prefs.getBool('vibrant_theme') ?? false;
      });
    }
    await widget.api.init();
    if (widget.api.hasSession) {
      try {
        await widget.api.get('/users/me');
        _sessionExpired = false;
      } on ApiException catch (error) {
        if (error.statusCode != 401) rethrow;
        _sessionExpired = true;
      }
    }
  }

  Future<void> _setVibrantTheme(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool('vibrant_theme', value)) {
      throw Exception('Não foi possível salvar as cores.');
    }
    if (mounted) setState(() => _vibrantTheme = value);
  }

  Future<void> _setTheme(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString('theme_mode', mode.name)) {
      throw Exception('Não foi possível salvar o tema.');
    }
    if (mounted) setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CorreAI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _vibrantTheme ? Colors.purple : Colors.deepOrange,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _vibrantTheme ? Colors.purple : Colors.deepOrange,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: _themeMode,
      home: AsyncView<void>(
        load: _initialize,
        builder: (context, _, _) => widget.api.hasSession && !_sessionExpired
            ? AppShell(
                state: _state,
                themeMode: _themeMode,
                onThemeChanged: _setTheme,
                vibrantTheme: _vibrantTheme,
                onVibrantThemeChanged: _setVibrantTheme,
                onLogout: () async {
                  await widget.api.logout();
                  if (mounted) setState(() => _sessionExpired = false);
                },
              )
            : LoginScreen(
                api: widget.api,
                previousSessionExpired: _sessionExpired,
                onAuthenticated: () => setState(() => _sessionExpired = false),
              ),
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.state,
    required this.themeMode,
    required this.onThemeChanged,
    required this.vibrantTheme,
    required this.onVibrantThemeChanged,
    required this.onLogout,
  });

  final AppState state;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode) onThemeChanged;
  final bool vibrantTheme;
  final Future<void> Function(bool) onVibrantThemeChanged;
  final Future<void> Function() onLogout;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _track = TrackController();
  final _settingsScroll = ScrollController();
  int _index = 0;
  bool _loggingOut = false;

  static const _titles = [
    'Início',
    'Atividades',
    'Gravar',
    'Desafios',
    'Conquistas',
    'Configurações',
  ];

  @override
  void dispose() {
    _track.dispose();
    _settingsScroll.dispose();
    super.dispose();
  }

  void _openCoach() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => CoachScreen(state: widget.state)),
    );
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    if (_track.status != TrackStatus.idle) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Finalize ou descarte a gravação antes de sair.'),
        ),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair da conta?'),
        content: const Text(
          'Alterações não salvas serão descartadas. Se esta sessão for '
          'anônima, você pode perder o acesso às atividades. Crie uma conta '
          'antes de sair para preservá-las.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _loggingOut = true);
    try {
      await widget.onLogout();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível sair. Tente novamente.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        state: widget.state,
        onProfileTap: () {
          if (_settingsScroll.hasClients) _settingsScroll.jumpTo(0);
          setState(() => _index = 5);
        },
      ),
      HistoryScreen(state: widget.state),
      TrackScreen(
        state: widget.state,
        controller: _track,
        isVisible: _index == 2,
        onSaved: () => setState(() => _index = 1),
      ),
      GoalsScreen(state: widget.state),
      AchievementsScreen(state: widget.state),
      _SettingsScreen(
        state: widget.state,
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
        vibrantTheme: widget.vibrantTheme,
        onVibrantThemeChanged: widget.onVibrantThemeChanged,
        scrollController: _settingsScroll,
        onLogout: _loggingOut ? null : _logout,
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('CorreAI • ${_titles[_index]}', maxLines: 1),
        leading: _index == 5
            ? BackButton(onPressed: () => setState(() => _index = 0))
            : null,
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Builder(
            builder: (drawerContext) => ListView(
              children: [
                const ListTile(title: Text('CorreAI')),
                ListTile(
                  leading: const Icon(Icons.psychology_outlined),
                  title: const Text('Coach', maxLines: 1),
                  onTap: () {
                    Navigator.pop(drawerContext);
                    _openCoach();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Configurações', maxLines: 1),
                  onTap: () {
                    Navigator.pop(drawerContext);
                    if (_settingsScroll.hasClients) _settingsScroll.jumpTo(0);
                    setState(() => _index = 5);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sair', maxLines: 1),
                  onTap: () {
                    Navigator.pop(drawerContext);
                    _logout();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      body: IndexedStack(index: _index, children: screens),
      floatingActionButton: _index == 0
          ? FloatingActionButton.extended(
              heroTag: 'coach',
              onPressed: _openCoach,
              icon: const Icon(Icons.psychology_outlined),
              label: const Text('Coach'),
            )
          : null,
      bottomNavigationBar: _index == 5
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Início',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history),
                  label: 'Atividades',
                ),
                NavigationDestination(
                  icon: Icon(Icons.play_circle_outline),
                  selectedIcon: Icon(Icons.play_circle),
                  label: 'Gravar',
                ),
                NavigationDestination(
                  icon: Icon(Icons.flag_outlined),
                  selectedIcon: Icon(Icons.flag),
                  label: 'Desafios',
                ),
                NavigationDestination(
                  icon: Icon(Icons.emoji_events_outlined),
                  selectedIcon: Icon(Icons.emoji_events),
                  label: 'Conquistas',
                ),
              ],
            ),
    );
  }
}

class _SettingsScreen extends StatelessWidget {
  const _SettingsScreen({
    required this.state,
    required this.themeMode,
    required this.onThemeChanged,
    required this.vibrantTheme,
    required this.onVibrantThemeChanged,
    required this.scrollController,
    required this.onLogout,
  });

  final AppState state;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode) onThemeChanged;
  final bool vibrantTheme;
  final Future<void> Function(bool) onVibrantThemeChanged;
  final ScrollController scrollController;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return ListView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProfileEditor(state: state),
            const Divider(height: 32),
            Text('Tema', style: Theme.of(context).textTheme.titleLarge),
            for (final (mode, label) in [
              (ThemeMode.system, 'Seguir o aparelho'),
              (ThemeMode.light, 'Claro'),
              (ThemeMode.dark, 'Escuro'),
            ])
              ListTile(
                title: Text(label),
                trailing: mode == themeMode ? const Icon(Icons.check) : null,
                onTap: () async {
                  try {
                    await onThemeChanged(mode);
                  } on Exception {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Não foi possível salvar o tema.'),
                        ),
                      );
                    }
                  }
                },
              ),
            const Divider(height: 32),
            Text('Cores', style: Theme.of(context).textTheme.titleLarge),
            for (final (value, label) in [
              (false, 'Laranja'),
              (true, 'Vibrante'),
            ])
              ListTile(
                title: Text(label),
                trailing: value == vibrantTheme
                    ? const Icon(Icons.check)
                    : null,
                onTap: () async {
                  try {
                    await onVibrantThemeChanged(value);
                  } on Exception {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Não foi possível salvar as cores.'),
                        ),
                      );
                    }
                  }
                },
              ),
            const Divider(height: 32),
            OutlinedButton.icon(
              onPressed: onLogout,
              icon: const Icon(Icons.logout),
              label: const Text('Sair'),
            ),
          ],
        ),
      ],
    );
  }
}
