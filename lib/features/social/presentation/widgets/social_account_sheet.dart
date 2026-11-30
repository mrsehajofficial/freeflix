import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/social_models.dart';
import '../social_provider.dart';

Future<void> showSocialHubSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const SocialHubSheet(),
  );
}

class SocialHubSheet extends ConsumerStatefulWidget {
  const SocialHubSheet({super.key});

  @override
  ConsumerState<SocialHubSheet> createState() => _SocialHubSheetState();
}

class _SocialHubSheetState extends ConsumerState<SocialHubSheet> {
  final _serverCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _displayCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _friendSearchCtrl = TextEditingController();

  bool _isRegister = false;
  bool _busy = false;
  String? _localError;
  List<SocialUser> _searchResults = const [];
  FriendTier _selectedTier = FriendTier.closeFriend;

  @override
  void initState() {
    super.initState();
    _serverCtrl.text = ref.read(socialProvider).serverUrl;
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _displayCtrl.dispose();
    _passwordCtrl.dispose();
    _friendSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    final targetServerUrl =
        kDebugMode ? _serverCtrl.text : ref.read(socialProvider).serverUrl;
    if (targetServerUrl.trim().isEmpty) {
      setState(() => _localError = 'Please enter a FreeFlix Cloud server URL.');
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
    });
    final notifier = ref.read(socialProvider.notifier);
    try {
      if (_isRegister) {
        await notifier.register(
          serverUrl: targetServerUrl,
          username: _usernameCtrl.text,
          email: _emailCtrl.text,
          displayName: _displayCtrl.text,
          password: _passwordCtrl.text,
        );
      } else {
        await notifier.login(
          serverUrl: targetServerUrl,
          identifier: _usernameCtrl.text,
          password: _passwordCtrl.text,
        );
      }
      _passwordCtrl.clear();
    } catch (e) {
      if (mounted) {
        setState(() => _localError = e.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _searchUsers(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _searchResults = const []);
      return;
    }
    try {
      final results = await ref
          .read(socialProvider.notifier)
          .searchUsers(query);
      if (mounted) setState(() => _searchResults = results);
    } catch (_) {}
  }

  Future<void> _addFriend(String username, FriendTier tier) async {
    setState(() {
      _busy = true;
      _localError = null;
    });
    try {
      await ref.read(socialProvider.notifier).setFriend(username, tier);
      _friendSearchCtrl.clear();
      if (mounted) setState(() => _searchResults = const []);
    } catch (e) {
      if (mounted) setState(() => _localError = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final social = ref.watch(socialProvider);
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          children: [
            Row(
              children: [
                Icon(
                  Icons.people_alt_rounded,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    social.isLoggedIn
                        ? 'Friends & Live Sync'
                        : 'FreeFlix Cloud Account',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (social.isLoggedIn)
                  Chip(
                    avatar: Icon(
                      social.isRealtimeConnected
                          ? Icons.bolt_rounded
                          : (social.isServerOnline
                                ? Icons.cloud_done_rounded
                                : Icons.cloud_off_rounded),
                      size: 16,
                      color:
                          (social.isRealtimeConnected || social.isServerOnline)
                          ? Colors.green
                          : theme.colorScheme.outline,
                    ),
                    label: Text(
                      social.isRealtimeConnected
                          ? 'Live'
                          : (social.isServerOnline ? 'Online' : 'Offline'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_localError != null || social.errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _localError ?? social.errorMessage!,
                  style: TextStyle(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            if (!social.isLoggedIn)
              _buildAuthForm(context, theme)
            else
              _buildLoggedInView(context, theme, social),
          ],
        );
      },
    );
  }

  Widget _buildAuthForm(BuildContext context, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Login')),
            ButtonSegment(value: true, label: Text('Register')),
          ],
          selected: {_isRegister},
          onSelectionChanged: (s) => setState(() {
            _isRegister = s.first;
            _localError = null;
          }),
        ),
        const SizedBox(height: 14),
        if (kDebugMode) ...[
          TextField(
            controller: _serverCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Python Backend URL',
              hintText: 'https://your-server.example.com',
              prefixIcon: Icon(Icons.dns_rounded),
              border: OutlineInputBorder(),
            ),
          ),
          if (_isInsecureRemoteHttp(_serverCtrl.text))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Warning: Using plain HTTP on a non-local host sends passwords and tokens unencrypted. Use HTTPS in production.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _usernameCtrl,
          decoration: InputDecoration(
            labelText: _isRegister ? 'Username' : 'Username or Email',
            prefixIcon: const Icon(Icons.person_outline_rounded),
            border: const OutlineInputBorder(),
          ),
        ),
        if (_isRegister) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _displayCtrl,
            decoration: const InputDecoration(
              labelText: 'Display Name (optional)',
              prefixIcon: Icon(Icons.badge_outlined),
              border: OutlineInputBorder(),
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _passwordCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Password',
            prefixIcon: Icon(Icons.lock_outline_rounded),
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => _submitAuth(),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy ? null : _submitAuth,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(_isRegister ? Icons.person_add_rounded : Icons.login),
          label: Text(_isRegister ? 'Create Account' : 'Sign In'),
        ),
      ],
    );
  }

  bool _isInsecureRemoteHttp(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != 'http') return false;
    final host = uri.host.toLowerCase();
    return host.isNotEmpty &&
        host != 'localhost' &&
        host != '127.0.0.1' &&
        host != '10.0.2.2' &&
        !host.startsWith('192.168.') &&
        !host.startsWith('10.');
  }

  Widget _buildLoggedInView(
    BuildContext context,
    ThemeData theme,
    SocialState social,
  ) {
    final user = social.currentUser!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: ListTile(
            leading: CircleAvatar(
              child: Text(
                user.displayName.isNotEmpty
                    ? user.displayName[0].toUpperCase()
                    : '?',
              ),
            ),
            title: Text(user.displayName),
            subtitle: Text(
              kDebugMode
                  ? '@${user.username} • ${social.serverUrl}'
                  : '@${user.username}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Sync now',
                  onPressed: social.isSyncing
                      ? null
                      : () => ref.read(socialProvider.notifier).syncAll(),
                  icon: const Icon(Icons.refresh_rounded),
                ),
                IconButton(
                  tooltip: 'Sign out',
                  onPressed: () => ref.read(socialProvider.notifier).logout(),
                  icon: const Icon(Icons.logout_rounded),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Add Friend or Close Friend',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Adding someone as Close Friend shares your playlists with them automatically (even one-sided). When you are in each other\'s Close Friends, Private Bookmarks are shared too.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _friendSearchCtrl,
                onChanged: _searchUsers,
                decoration: const InputDecoration(
                  labelText: 'Search or enter username',
                  prefixIcon: Icon(Icons.search_rounded),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            DropdownButton<FriendTier>(
              value: _selectedTier,
              items: const [
                DropdownMenuItem(
                  value: FriendTier.closeFriend,
                  child: Text('Close Friend'),
                ),
                DropdownMenuItem(
                  value: FriendTier.friend,
                  child: Text('Friend'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _selectedTier = v);
              },
            ),
            const SizedBox(width: 6),
            FilledButton(
              onPressed: _busy || _friendSearchCtrl.text.trim().isEmpty
                  ? null
                  : () => _addFriend(_friendSearchCtrl.text, _selectedTier),
              child: const Text('Add'),
            ),
          ],
        ),
        if (_searchResults.isNotEmpty) ...[
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: _searchResults
                  .map(
                    (u) => ListTile(
                      dense: true,
                      title: Text(u.displayName),
                      subtitle: Text('@${u.username}'),
                      trailing: TextButton(
                        onPressed: _busy
                            ? null
                            : () => _addFriend(u.username, _selectedTier),
                        child: Text(
                          _selectedTier == FriendTier.closeFriend
                              ? 'Add Close Friend'
                              : 'Add Friend',
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Your Friends (${social.outgoingFriends.length})',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        if (social.outgoingFriends.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No friends added yet.'),
          )
        else
          ...social.outgoingFriends.map(
            (entry) => Card(
              child: ListTile(
                leading: Icon(
                  entry.isMutualCloseFriend
                      ? Icons.favorite_rounded
                      : (entry.tier == FriendTier.closeFriend
                            ? Icons.star_rounded
                            : Icons.person_rounded),
                  color: entry.isMutualCloseFriend
                      ? Colors.pinkAccent
                      : (entry.tier == FriendTier.closeFriend
                            ? Colors.amber
                            : theme.colorScheme.primary),
                ),
                title: Text(entry.user.displayName),
                subtitle: Text(
                  '@${entry.user.username} • ${entry.isMutualCloseFriend ? 'Mutual Close Friends (Playlists + Private Bookmarks)' : (entry.tier == FriendTier.closeFriend ? 'Close Friend (Your playlists shared)' : 'Friend')}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) {
                    final notifier = ref.read(socialProvider.notifier);
                    if (action == 'close_friend') {
                      notifier.setFriend(
                        entry.user.username,
                        FriendTier.closeFriend,
                      );
                    } else if (action == 'friend') {
                      notifier.setFriend(
                        entry.user.username,
                        FriendTier.friend,
                      );
                    } else if (action == 'remove') {
                      notifier.removeFriend(entry.user.id);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'close_friend',
                      child: Text('Set as Close Friend'),
                    ),
                    PopupMenuItem(
                      value: 'friend',
                      child: Text('Set as Friend'),
                    ),
                    PopupMenuItem(
                      value: 'remove',
                      child: Text('Remove'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (social.incomingFriends.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Added You (${social.incomingFriends.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          ...social.incomingFriends.map((entry) {
            final alreadyClose = entry.reverseTier == FriendTier.closeFriend;
            return Card(
              child: ListTile(
                title: Text(entry.user.displayName),
                subtitle: Text(
                  '@${entry.user.username} added you as ${entry.tier == FriendTier.closeFriend ? 'Close Friend' : 'Friend'}',
                ),
                trailing: alreadyClose
                    ? const Chip(label: Text('Mutual'))
                    : TextButton(
                        onPressed: () => _addFriend(
                          entry.user.username,
                          FriendTier.closeFriend,
                        ),
                        child: const Text('Add Close Friend'),
                      ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
