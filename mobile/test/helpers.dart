import 'dart:convert';
import 'dart:io';

import 'package:rewify/core/utils/json.dart';
import 'package:rewify/features/catalog/domain/catalog.dart';
import 'package:rewify/features/games/domain/content.dart';

Json _read(String path) => asObj(jsonDecode(File(path).readAsStringSync()));

Catalog loadCatalog() => Catalog.fromJson(_read('assets/catalog/catalog.json'));

GameContent loadContent() => GameContent.fromJson(
  quiz: _read('assets/content/quiz.json'),
  guess: _read('assets/content/guess.json'),
  words: _read('assets/content/words.json'),
  party: _read('assets/content/party.json'),
);

GameDefinition fakeGame(String engine, [Json config = const {}]) => GameDefinition(id: 'c00-01', title: 'Test', categoryId: 0, engine: engine, config: config);
