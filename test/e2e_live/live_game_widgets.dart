import 'package:flutter/material.dart';

import 'package:shella/games/online/ai_real_online.dart';
import 'package:shella/games/online/bluff_online.dart';
import 'package:shella/games/online/blocade_online.dart';
import 'package:shella/games/online/fake_artist_online.dart';
import 'package:shella/games/online/ghost_word_online.dart';
import 'package:shella/games/online/love_letter_online.dart';
import 'package:shella/games/online/ludo_online.dart';
import 'package:shella/games/online/never_have_i_online.dart';
import 'package:shella/games/online/pair_quiz_online.dart';
import 'package:shella/games/online/password_online.dart';
import 'package:shella/games/online/proverb_online.dart';
import 'package:shella/games/online/reactor_quiz_online.dart';
import 'package:shella/games/online/three_rounds_online.dart';
import 'package:shella/games/online/travel_bag_online.dart';
import 'package:shella/games/online/who_said_online.dart';
import 'package:shella/games/online/wink_murder_online.dart';
import 'package:shella/games/online/word_story_online.dart';

/// Builds any of the new online game screens for the live host/guest pass.
/// Every one of them takes the same four arguments.
Widget buildLiveGame(
  String game, {
  required bool isHost,
  required String roomCode,
  required String playerName,
  required List<dynamic> roomPlayers,
}) {
  switch (game) {
    case 'never_have_i':
      return NeverHaveIOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'proverb':
      return ProverbOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'who_said':
      return WhoSaidOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'word_story':
      return WordStoryOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'travel_bag':
      return TravelBagOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'password':
      return PasswordOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'bluff':
      return BluffOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'ai_real':
      return AiRealOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'ghost_word':
      return GhostWordOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'pair_quiz':
      return PairQuizOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'wink_murder':
      return WinkMurderOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'three_rounds':
      return ThreeRoundsOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'fake_artist':
      return FakeArtistOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'reactor_quiz':
      return ReactorQuizOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'love_letter':
      return LoveLetterOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'ludo':
      return LudoOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    case 'blocade':
      return BlocadeOnline(
          isHost: isHost,
          roomCode: roomCode,
          playerName: playerName,
          roomPlayers: roomPlayers);
    default:
      throw StateError('unknown live game: $game');
  }
}
