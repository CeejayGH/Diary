// models.dart
class Post {
  final String id;
  final String userId;
  final String userName;
  final String? userProfileImage;
  final String content;
  final List<PostMedia> media;
  final DateTime timestamp;
  List<Reaction> reactions;
  List<Comment> comments;
  final PostType type;

  Post({
    required this.id,
    required this.userId,
    required this.userName,
    this.userProfileImage,
    required this.content,
    required this.media,
    required this.timestamp,
    required this.reactions,
    required this.comments,
    required this.type,
  });

  int get totalReactions {
    final reactionCounts = <String, int>{};
    for (var reaction in reactions) {
      reactionCounts[reaction.type] = (reactionCounts[reaction.type] ?? 0) + 1;
    }
    return reactionCounts.values.fold(0, (sum, count) => sum + count);
  }

  String? getUserReaction(String userId) {
    try {
      final userReaction = reactions.firstWhere(
        (r) => r.userId == userId,
      );
      return userReaction.type;
    } catch (e) {
      return null;
    }
  }

  void toggleReaction(String userId, String userName, String type) {
    final existingIndex = reactions.indexWhere((r) => r.userId == userId);
    
    if (existingIndex >= 0) {
      if (reactions[existingIndex].type == type) {
        reactions.removeAt(existingIndex);
      } else {
        reactions[existingIndex] = Reaction(
          userId: userId,
          userName: userName,
          type: type,
          timestamp: DateTime.now(),
        );
      }
    } else {
      reactions.add(Reaction(
        userId: userId,
        userName: userName,
        type: type,
        timestamp: DateTime.now(),
      ));
    }
  }
}

class PostMedia {
  final String url;
  final MediaType type;

  PostMedia({
    required this.url,
    required this.type,
  });
}

class Reaction {
  final String userId;
  final String userName;
  final String type;
  final DateTime timestamp;

  Reaction({
    required this.userId,
    required this.userName,
    required this.type,
    required this.timestamp,
  });
}

class Comment {
  final String id;
  final String userId;
  final String userName;
  final String? userProfileImage;
  final String content;
  final DateTime timestamp;
  List<Reaction> reactions;
  List<Comment> replies;

  Comment({
    required this.id,
    required this.userId,
    required this.userName,
    this.userProfileImage,
    required this.content,
    required this.timestamp,
    required this.reactions,
    required this.replies,
  });
}

enum PostType { text, image, video, mixed }
enum MediaType { image, video }