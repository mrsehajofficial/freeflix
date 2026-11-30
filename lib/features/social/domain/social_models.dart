import '../../../core/domain/entity/multimedia_item.dart';

enum FriendTier {
  friend('friend'),
  closeFriend('close_friend');

  const FriendTier(this.apiValue);
  final String apiValue;

  static FriendTier fromApi(String? value) {
    return value == 'close_friend' ? FriendTier.closeFriend : FriendTier.friend;
  }
}

enum PlaylistVisibility {
  private('private', 'Private'),
  closeFriends('close_friends', 'Close Friends'),
  friends('friends', 'Friends');

  const PlaylistVisibility(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static PlaylistVisibility fromApi(String? value) {
    return switch (value) {
      'private' => PlaylistVisibility.private,
      'friends' => PlaylistVisibility.friends,
      _ => PlaylistVisibility.closeFriends,
    };
  }
}

class SocialUser {
  final String id;
  final String username;
  final String displayName;
  final String? email;

  const SocialUser({
    required this.id,
    required this.username,
    required this.displayName,
    this.email,
  });

  factory SocialUser.fromJson(Map<String, dynamic> json) {
    return SocialUser(
      id: (json['id'] as String?) ?? '',
      username: (json['username'] as String?) ?? '',
      displayName:
          (json['display_name'] as String?) ??
          (json['username'] as String?) ??
          '',
      email: json['email'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'display_name': displayName,
    'email': email,
  };
}

class FriendEntry {
  final SocialUser user;
  final FriendTier tier;
  final FriendTier? reverseTier;
  final bool isMutualCloseFriend;
  final int updatedAt;

  const FriendEntry({
    required this.user,
    required this.tier,
    this.reverseTier,
    this.isMutualCloseFriend = false,
    required this.updatedAt,
  });

  factory FriendEntry.fromJson(Map<String, dynamic> json) {
    return FriendEntry(
      user: SocialUser.fromJson(
        Map<String, dynamic>.from(json['user'] as Map),
      ),
      tier: FriendTier.fromApi(json['tier'] as String?),
      reverseTier: json['reverse_tier'] != null
          ? FriendTier.fromApi(json['reverse_tier'] as String?)
          : null,
      isMutualCloseFriend: (json['is_mutual_close_friend'] as bool?) ?? false,
      updatedAt: (json['updated_at'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'user': user.toJson(),
    'tier': tier.apiValue,
    'reverse_tier': reverseTier?.apiValue,
    'is_mutual_close_friend': isMutualCloseFriend,
    'updated_at': updatedAt,
  };
}

class PlaylistItemEntry {
  final String id;
  final String playlistId;
  final String itemUrl;
  final String title;
  final String posterUrl;
  final String? bannerUrl;
  final String contentType;
  final String? provider;
  final int? year;
  final double? score;
  final Map<String, dynamic> metadata;
  final int position;
  final String addedBy;
  final int createdAt;

  const PlaylistItemEntry({
    required this.id,
    required this.playlistId,
    required this.itemUrl,
    required this.title,
    required this.posterUrl,
    this.bannerUrl,
    this.contentType = 'movie',
    this.provider,
    this.year,
    this.score,
    this.metadata = const {},
    this.position = 0,
    this.addedBy = '',
    this.createdAt = 0,
  });

  factory PlaylistItemEntry.fromJson(Map<String, dynamic> json) {
    return PlaylistItemEntry(
      id: (json['id'] as String?) ?? '',
      playlistId: (json['playlist_id'] as String?) ?? '',
      itemUrl: (json['item_url'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      posterUrl: (json['poster_url'] as String?) ?? '',
      bannerUrl: json['banner_url'] as String?,
      contentType: (json['content_type'] as String?) ?? 'movie',
      provider: json['provider'] as String?,
      year: (json['year'] as num?)?.toInt(),
      score: (json['score'] as num?)?.toDouble(),
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : const {},
      position: (json['position'] as num?)?.toInt() ?? 0,
      addedBy: (json['added_by'] as String?) ?? '',
      createdAt: (json['created_at'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'playlist_id': playlistId,
    'item_url': itemUrl,
    'title': title,
    'poster_url': posterUrl,
    'banner_url': bannerUrl,
    'content_type': contentType,
    'provider': provider,
    'year': year,
    'score': score,
    'metadata': metadata,
    'position': position,
    'added_by': addedBy,
    'created_at': createdAt,
  };

  MultimediaItem toMultimediaItem() {
    if (metadata.isNotEmpty && metadata['url'] != null) {
      return MultimediaItem.fromJson(metadata);
    }
    return MultimediaItem(
      title: title,
      url: itemUrl,
      posterUrl: posterUrl,
      bannerUrl: bannerUrl,
      contentType: MultimediaItem.parseContentType(contentType),
      provider: provider,
      year: year,
      score: score,
    );
  }
}

class SharedPlaylist {
  final String id;
  final String ownerId;
  final String ownerUsername;
  final String ownerDisplayName;
  final String name;
  final String? description;
  final PlaylistVisibility visibility;
  final bool isOwner;
  final List<PlaylistItemEntry> items;
  final int createdAt;
  final int updatedAt;

  const SharedPlaylist({
    required this.id,
    required this.ownerId,
    required this.ownerUsername,
    required this.ownerDisplayName,
    required this.name,
    this.description,
    this.visibility = PlaylistVisibility.closeFriends,
    this.isOwner = true,
    this.items = const [],
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  factory SharedPlaylist.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return SharedPlaylist(
      id: (json['id'] as String?) ?? '',
      ownerId: (json['owner_id'] as String?) ?? '',
      ownerUsername: (json['owner_username'] as String?) ?? '',
      ownerDisplayName: (json['owner_display_name'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      description: json['description'] as String?,
      visibility: PlaylistVisibility.fromApi(json['visibility'] as String?),
      isOwner: (json['is_owner'] as bool?) ?? true,
      items: rawItems
          .map(
            (e) => PlaylistItemEntry.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList(),
      createdAt: (json['created_at'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updated_at'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'owner_username': ownerUsername,
    'owner_display_name': ownerDisplayName,
    'name': name,
    'description': description,
    'visibility': visibility.apiValue,
    'is_owner': isOwner,
    'items': items.map((e) => e.toJson()).toList(),
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  SharedPlaylist copyWith({
    String? name,
    String? description,
    PlaylistVisibility? visibility,
    List<PlaylistItemEntry>? items,
    int? updatedAt,
  }) {
    return SharedPlaylist(
      id: id,
      ownerId: ownerId,
      ownerUsername: ownerUsername,
      ownerDisplayName: ownerDisplayName,
      name: name ?? this.name,
      description: description ?? this.description,
      visibility: visibility ?? this.visibility,
      isOwner: isOwner,
      items: items ?? this.items,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class PrivateBookmark {
  final String id;
  final String ownerId;
  final String ownerUsername;
  final String ownerDisplayName;
  final String itemUrl;
  final String title;
  final String posterUrl;
  final String? bannerUrl;
  final String contentType;
  final String? provider;
  final String? note;
  final Map<String, dynamic> metadata;
  final bool isOwner;
  final int createdAt;
  final int updatedAt;

  const PrivateBookmark({
    required this.id,
    required this.ownerId,
    required this.ownerUsername,
    required this.ownerDisplayName,
    required this.itemUrl,
    required this.title,
    required this.posterUrl,
    this.bannerUrl,
    this.contentType = 'movie',
    this.provider,
    this.note,
    this.metadata = const {},
    this.isOwner = true,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  factory PrivateBookmark.fromJson(Map<String, dynamic> json) {
    return PrivateBookmark(
      id: (json['id'] as String?) ?? '',
      ownerId: (json['owner_id'] as String?) ?? '',
      ownerUsername: (json['owner_username'] as String?) ?? '',
      ownerDisplayName: (json['owner_display_name'] as String?) ?? '',
      itemUrl: (json['item_url'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      posterUrl: (json['poster_url'] as String?) ?? '',
      bannerUrl: json['banner_url'] as String?,
      contentType: (json['content_type'] as String?) ?? 'movie',
      provider: json['provider'] as String?,
      note: json['note'] as String?,
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : const {},
      isOwner: (json['is_owner'] as bool?) ?? true,
      createdAt: (json['created_at'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updated_at'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'owner_username': ownerUsername,
    'owner_display_name': ownerDisplayName,
    'item_url': itemUrl,
    'title': title,
    'poster_url': posterUrl,
    'banner_url': bannerUrl,
    'content_type': contentType,
    'provider': provider,
    'note': note,
    'metadata': metadata,
    'is_owner': isOwner,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  MultimediaItem toMultimediaItem() {
    if (metadata.isNotEmpty && metadata['url'] != null) {
      return MultimediaItem.fromJson(metadata);
    }
    return MultimediaItem(
      title: title,
      url: itemUrl,
      posterUrl: posterUrl,
      bannerUrl: bannerUrl,
      contentType: MultimediaItem.parseContentType(contentType),
      provider: provider,
    );
  }
}
