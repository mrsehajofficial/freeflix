import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/layout_constants.dart';
import '../../../social/domain/social_models.dart';
import '../../../social/presentation/social_provider.dart';
import '../../../social/presentation/widgets/playlist_dialogs.dart';
import '../../../social/presentation/widgets/social_account_sheet.dart';

class PlaylistsTab extends ConsumerWidget {
  const PlaylistsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final social = ref.watch(socialProvider);
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () => ref.read(socialProvider.notifier).syncAll(),
      child: ListView(
        padding: const EdgeInsets.all(LayoutConstants.spacingMd).copyWith(
          bottom: LayoutConstants.shellBottomContentPadding(context),
        ),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => showCreateOrEditPlaylistDialog(context, ref),
                icon: const Icon(Icons.playlist_add_rounded),
                label: const Text('New Playlist'),
              ),
              OutlinedButton.icon(
                onPressed: () => showSocialHubSheet(context),
                icon: Icon(
                  social.isLoggedIn
                      ? Icons.people_alt_rounded
                      : Icons.login_rounded,
                ),
                label: Text(
                  social.isLoggedIn
                      ? '@${social.currentUser!.username} (${social.outgoingFriends.length} friends)'
                      : 'Sign In & Friends',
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
                    color: (social.isRealtimeConnected || social.isServerOnline)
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
          const SizedBox(height: 16),
          Text(
            'My Playlists (${social.ownedPlaylists.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (social.ownedPlaylists.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'No playlists yet. Tap "New Playlist" to create one—your Close Friends will see it automatically.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            ...social.ownedPlaylists.map(
              (pl) => _PlaylistTile(playlist: pl),
            ),
          const SizedBox(height: 20),
          Text(
            'Shared With Me (${social.sharedPlaylists.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (social.sharedPlaylists.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  social.isLoggedIn
                      ? 'When someone adds you to their Close Friends, their shared playlists will appear here in real time.'
                      : 'Sign in with a FreeFlix account to receive shared playlists from friends.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            ...social.sharedPlaylists.map(
              (pl) => _PlaylistTile(playlist: pl),
            ),
        ],
      ),
    );
  }
}

class _PlaylistTile extends ConsumerWidget {
  final SharedPlaylist playlist;

  const _PlaylistTile({required this.playlist});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final subtitle = playlist.isOwner
        ? '${playlist.items.length} items • ${playlist.visibility.label}'
        : 'From @${playlist.ownerUsername} • ${playlist.items.length} items';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(
            playlist.isOwner
                ? (playlist.visibility == PlaylistVisibility.private
                      ? Icons.lock_outline_rounded
                      : Icons.playlist_play_rounded)
                : Icons.group_rounded,
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        title: Text(
          playlist.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(subtitle),
        onTap: () => showPlaylistDetailSheet(context, playlist.id),
        trailing: playlist.isOwner
            ? PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value == 'edit') {
                    await showCreateOrEditPlaylistDialog(
                      context,
                      ref,
                      existing: playlist,
                    );
                  } else if (value == 'delete') {
                    await ref
                        .read(socialProvider.notifier)
                        .deletePlaylist(playlist.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              )
            : const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
