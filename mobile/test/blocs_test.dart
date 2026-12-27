import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rewify/core/error/failure.dart';
import 'package:rewify/core/realtime/realtime_client.dart';
import 'package:rewify/core/utils/json.dart';
import 'package:rewify/features/auth/domain/auth_repository.dart';
import 'package:rewify/features/auth/domain/user_profile.dart';
import 'package:rewify/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:rewify/features/games/engines/board/tic_tac_toe.dart';
import 'package:rewify/features/multiplayer/data/room_channel.dart';
import 'package:rewify/features/multiplayer/presentation/local/local_match_cubit.dart';
import 'package:rewify/features/multiplayer/presentation/online/room_bloc.dart';

import 'helpers.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _FakeTransport implements RoomTransport {
  final controller = StreamController<Json>.broadcast();
  final sent = <String>[];
  Map<String, int>? finished;

  @override
  String get roomId => 'room-1';

  @override
  Stream<Json> get messages => controller.stream;

  @override
  Stream<ConnectionStatus> get connection => const Stream.empty();

  @override
  void open({required String gameId, required int maxPlayers}) => sent.add('join');

  @override
  void resync() => sent.add('resync');

  @override
  void start() => sent.add('start');

  @override
  void action(String type, Json data) => sent.add('action:$type');

  @override
  void finish(Map<String, int> scores) => finished = scores;

  @override
  void close() => controller.close();
}

const _user = UserProfile(id: 1, username: 'gamer_pro', email: 'g@x.com', role: UserRole.player, coins: 100);

Json _room({String status = 'PLAYING', String host = 'a', int matchId = 1}) => {
  'id': 'room-1',
  'gameId': 'c07-09',
  'host': host,
  'status': status,
  'members': ['a', 'b'],
  'players': ['a', 'b'],
  'maxPlayers': 2,
  'seed': 7,
  'matchId': matchId,
};

Json _action(int seq, String sender, int cell) => {
  'type': 'ACTION',
  'action': {
    'seq': seq,
    'sender': sender,
    'type': 'move',
    'data': {'cell': cell},
    'serverTime': seq,
  },
};

void main() {
  group('AuthBloc', () {
    late _MockAuthRepository repo;

    setUp(() {
      repo = _MockAuthRepository();
      when(() => repo.sessionExpired).thenAnswer((_) => const Stream.empty());
    });

    blocTest<AuthBloc, AuthState>(
      'restores a stored session',
      build: () {
        when(() => repo.restoreSession()).thenAnswer((_) async => _user);
        return AuthBloc(repo);
      },
      act: (b) => b.add(const AuthStarted()),
      expect: () => [const AuthState(status: AuthStatus.authenticated, user: _user)],
    );

    blocTest<AuthBloc, AuthState>(
      'shows a French error on bad credentials',
      build: () {
        when(
          () => repo.login(
            username: any(named: 'username'),
            password: any(named: 'password'),
          ),
        ).thenThrow(const UnauthorizedFailure('Identifiant ou mot de passe incorrect.'));
        return AuthBloc(repo);
      },
      act: (b) => b.add(const AuthLoginRequested('x', 'y')),
      expect: () => [const AuthState(busy: true), const AuthState(error: 'Identifiant ou mot de passe incorrect.')],
    );

    blocTest<AuthBloc, AuthState>(
      'patches the balance after a reward',
      build: () => AuthBloc(repo),
      seed: () => const AuthState(status: AuthStatus.authenticated, user: _user),
      act: (b) => b.add(const AuthStatsPatched(coins: 250)),
      expect: () => [AuthState(status: AuthStatus.authenticated, user: _user.copyWith(coins: 250))],
    );
  });

  group('RoomBloc (online lockstep)', () {
    final rules = TicTacToeGame(fakeGame('tic_tac_toe'));

    test('replays the SYNC log, then applies live actions in order', () async {
      final transport = _FakeTransport();
      final bloc = RoomBloc(channel: transport, game: rules, me: 'b', gameId: 'c07-09');
      transport.controller.add({
        'type': 'SYNC',
        'room': _room(),
        'log': [_action(1, 'a', 0)['action']],
      });
      // seq 3 arrives before seq 2: it must wait.
      transport.controller.add(_action(3, 'a', 1));
      transport.controller.add(_action(2, 'b', 4));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final s = bloc.state.gameState! as TicTacToeState;
      expect(bloc.state.phase, RoomPhase.playing);
      expect(s.cells[0], 0);
      expect(s.cells[4], 1);
      expect(s.cells[1], 0);
      await bloc.close();
    });

    test('the host reports the result once when the rules say the match is over', () async {
      final transport = _FakeTransport();
      final bloc = RoomBloc(channel: transport, game: rules, me: 'a', gameId: 'c07-09');
      transport.controller.add({'type': 'START', 'room': _room()});
      var seq = 0;
      for (final (p, cell) in [('a', 0), ('b', 3), ('a', 1), ('b', 4), ('a', 2)]) {
        transport.controller.add(_action(++seq, p, cell));
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state.phase, RoomPhase.finished);
      expect(transport.finished, {'a': 1, 'b': 0});
      await bloc.close();
    });

    test('ignores a SYNC meant for another room', () async {
      final transport = _FakeTransport();
      final bloc = RoomBloc(channel: transport, game: rules, me: 'a', gameId: 'c07-09');
      transport.controller.add({
        'type': 'SYNC',
        'room': {..._room(), 'id': 'other'},
        'log': <Object>[],
      });
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.phase, RoomPhase.joining);
      await bloc.close();
    });
  });

  test('LocalMatchCubit lets a bot answer the human', () async {
    final cubit = LocalMatchCubit(game: TicTacToeGame(fakeGame('tic_tac_toe')), humans: ['me'], botCount: 1, seed: 1, botDelay: Duration.zero);
    cubit.act('move', {'cell': 4});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final s = cubit.state.gameState! as TicTacToeState;
    expect(s.cells.where((c) => c != -1), hasLength(2), reason: 'the bot replied');
    expect(s.turn, 0);
    await cubit.close();
  });
}
