import 'package:equatable/equatable.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class PostAuthor {
  const PostAuthor({required this.id, required this.username, this.avatar, required this.level, required this.role});

  factory PostAuthor.fromJson(Json j) =>
      PostAuthor(id: j.integer('id'), username: j.str('username'), avatar: j.strOrNull('avatar'), level: j.integer('level', 1), role: j.str('role', 'PLAYER'));

  final int id;
  final String username;
  final String? avatar;
  final int level;
  final String role;
}

class Post extends Equatable {
  const Post({required this.id, required this.author, required this.content, this.mediaUrl, required this.likes, required this.likedByMe, this.createdAt});

  factory Post.fromJson(Json j) => Post(
    id: j.integer('id'),
    author: PostAuthor.fromJson(j.obj('author')),
    content: j.str('content'),
    mediaUrl: j.strOrNull('mediaUrl'),
    likes: j.integer('likes'),
    likedByMe: j.boolean('likedByMe'),
    createdAt: j.date('createdAt'),
  );

  final int id;
  final PostAuthor author;
  final String content;
  final String? mediaUrl;
  final int likes;
  final bool likedByMe;
  final DateTime? createdAt;

  Post toggledLike() =>
      Post(id: id, author: author, content: content, mediaUrl: mediaUrl, likes: likes + (likedByMe ? -1 : 1), likedByMe: !likedByMe, createdAt: createdAt);

  @override
  List<Object?> get props => [id, likes, likedByMe, content];
}

class SocialRepository {
  SocialRepository(this._api);

  final ApiClient _api;

  Future<List<Post>> feed() async => (await _api.getList('/social/feed')).map(Post.fromJson).toList();

  Future<Post> publish(String content, {String? mediaUrl}) async =>
      Post.fromJson(await _api.postJson('/social/posts', body: {'content': content, 'mediaUrl': ?mediaUrl}));

  Future<Post> toggleLike(int postId) async => Post.fromJson(await _api.postJson('/social/posts/$postId/like'));

  Future<void> delete(int postId) => _api.delete('/social/posts/$postId');
}
