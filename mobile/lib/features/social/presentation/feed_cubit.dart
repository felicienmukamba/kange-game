import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failure.dart';
import '../data/social_repository.dart';

class FeedState extends Equatable {
  const FeedState({this.posts = const [], this.loading = true, this.publishing = false, this.error});

  final List<Post> posts;
  final bool loading;
  final bool publishing;
  final String? error;

  FeedState copyWith({List<Post>? posts, bool? loading, bool? publishing, String? error}) =>
      FeedState(posts: posts ?? this.posts, loading: loading ?? this.loading, publishing: publishing ?? this.publishing, error: error);

  @override
  List<Object?> get props => [posts, loading, publishing, error];
}

class FeedCubit extends Cubit<FeedState> {
  FeedCubit(this._repository) : super(const FeedState());

  final SocialRepository _repository;

  Future<void> load() async {
    try {
      emit(state.copyWith(posts: await _repository.feed(), loading: false));
    } on Failure catch (f) {
      emit(state.copyWith(loading: false, error: f.message));
    }
  }

  Future<bool> publish(String content) async {
    if (content.trim().isEmpty) return false;
    emit(state.copyWith(publishing: true));
    try {
      final post = await _repository.publish(content.trim());
      emit(state.copyWith(posts: [post, ...state.posts], publishing: false));
      return true;
    } on Failure catch (f) {
      emit(state.copyWith(publishing: false, error: f.message));
      return false;
    }
  }

  /// Optimistic like; rolled back if the server refuses.
  Future<void> toggleLike(Post post) async {
    _replace(post.toggledLike());
    try {
      _replace(await _repository.toggleLike(post.id));
    } on Failure catch (f) {
      _replace(post);
      emit(state.copyWith(error: f.message));
    }
  }

  Future<void> delete(Post post) async {
    final before = state.posts;
    emit(
      state.copyWith(
        posts: [
          for (final p in before)
            if (p.id != post.id) p,
        ],
      ),
    );
    try {
      await _repository.delete(post.id);
    } on Failure catch (f) {
      emit(state.copyWith(posts: before, error: f.message));
    }
  }

  void _replace(Post post) => emit(state.copyWith(posts: [for (final p in state.posts) p.id == post.id ? post : p]));
}
