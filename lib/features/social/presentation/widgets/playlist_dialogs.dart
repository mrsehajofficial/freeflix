import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entity/multimedia_item.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/image_fallbacks.dart';
import '../../../../core/utils/layout_constants.dart';
import '../../../../shared/widgets/multimedia_card.dart';
import '../../domain/social_models.dart';
import '../social_provider.dart';

Future<SharedPlaylist?> showCreateOrEditPlaylistDialog(
  BuildContext context,
  WidgetRef ref, {
  SharedPlaylist? existing,
}) {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final descCtrl = TextEditingController(text: existing?.description ?? '');
  var visibility = existing?.visibility ?? PlaylistVisibility.closeFriends;

  return showDialog<SharedPlaylist>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'New Playlist' : 'Edit Playlist'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Playlist Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<PlaylistVisibility>(
                initialValue: visibility,
                decoration: const InputDecoration(
                  labelText: 'Sharing Visibility',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: PlaylistVisibility.closeFriends,
                    child: Text('Close Friends (Auto-shared)'),
                  ),
                  DropdownMenuItem(
                    value: PlaylistVisibility.friends,
                    child: Text('All Friends & Close Friends'),
                  ),
                  DropdownMenuItem(
                    value: PlaylistVisibility.private,
                    child: Text('Only Me (Private)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => visibility = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final notifier = ref.read(socialProvider.notifier);
                if (existing == null) {
                  final created = await notifier.createPlaylist(
                    name: name,
                    description: descCtrl.text,
                    visibility: visibility,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, created);
                } else {
                  await notifier.updatePlaylist(
                    playlistId: existing.id,
                    name: name,
                    description: descCtrl.text,
                    visibility: visibility,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, existing);
                }
              },
              child: Text(existing == null ? 'Create' : 'Save'),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> showAddToPlaylistSheet(
  BuildContext context,
  MultimediaItem item,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => _AddToPlaylistSheet(item: item),
  );
}

class _AddToPlaylistSheet extends ConsumerWidget {
  final MultimediaItem item;

  const _AddToPlaylistSheet({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final social = ref.watch(socialProvider);
    final notifier = ref.read(socialProvider.notifier);
    final playlists = social.ownedPlaylists;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Add to Playlist',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final created = await showCreateOrEditPlaylistDialog(
                      context,
                      ref,
                    );
                    if (created != null) {
                      await notifier.addItemToPlaylist(created.id, item);
                    }
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New Playlist'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text('Create a playlist to save this title.'),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  itemBuilder: (context, index) {
                    final pl = playlists[index];
                    final existingItem = pl.items
                        .where((e) => e.itemUrl == item.url)
                        .firstOrNull;
                    final added = existingItem != null;
                    return CheckboxListTile(
                      value: added,
                      title: Text(pl.name),
                      subtitle: Text(
                        '${pl.items.length} items • ${pl.visibility.label}',
                      ),
                      onChanged: (_) async {
                        if (added) {
                          await notifier.removeItemFromPlaylist(
                            pl.id,
                            existingItem.id,
                          );
                        } else {
                          await notifier.addItemToPlaylist(pl.id, item);
                        }
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showPlaylistDetailSheet(
  BuildContext context,
  String playlistId,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PlaylistDetailSheet(playlistId: playlistId),
  );
}

class _PlaylistDetailSheet extends ConsumerWidget {
  final String playlistId;

  const _PlaylistDetailSheet({required this.playlistId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final social = ref.watch(socialProvider);
    final playlist = [
      ...social.ownedPlaylists,
      ...social.sharedPlaylists,
    ].where((p) => p.id == playlistId).firstOrNull;

    if (playlist == null) {
      return const SizedBox(
        height: 200,
        child: Center(child: Text('Playlist unavailable')),
      );
    }

    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          playlist.name,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          playlist.isOwner
                              ? '${playlist.items.length} items • ${playlist.visibility.label}'
                              : 'Shared by @${playlist.ownerUsername} • ${playlist.items.length} items',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (playlist.description != null &&
                            playlist.description!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              playlist.description!,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (playlist.isOwner)
                    IconButton(
                      tooltip: 'Edit playlist',
                      onPressed: () => showCreateOrEditPlaylistDialog(
                        context,
                        ref,
                        existing: playlist,
                      ),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: playlist.items.isEmpty
                  ? const Center(
                      child: Text(
                        'No titles yet. Open any movie or show and tap Add to Playlist.',
                      ),
                    )
                  : GridView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.all(LayoutConstants.spacingMd),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 160,
                            childAspectRatio: 2 / 3.4,
                            crossAxisSpacing: LayoutConstants.spacingMd,
                            mainAxisSpacing: LayoutConstants.spacingMd,
                          ),
                      itemCount: playlist.items.length,
                      itemBuilder: (context, index) {
                        final entry = playlist.items[index];
                        final multimedia = entry.toMultimediaItem();
                        return Stack(
                          children: [
                            MultimediaCard(
                              imageUrl:
                                  AppImageFallbacks.poster(
                                    entry.posterUrl,
                                    label: entry.title,
                                  ) ??
                                  '',
                              title: entry.title,
                              heroTag:
                                  'playlist_${playlist.id}_${entry.id}_$index',
                              onTap: () {
                                Navigator.pop(context);
                                DetailsRoute(
                                  $extra: DetailsRouteExtra(item: multimedia),
                                ).push<void>(context);
                              },
                            ),
                            if (playlist.isOwner)
                              Positioned(
                                top: 4,
                                right: 4,
                                child: Material(
                                  color: Colors.black54,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => ref
                                        .read(socialProvider.notifier)
                                        .removeItemFromPlaylist(
                                          playlist.id,
                                          entry.id,
                                        ),
                                    child: const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
