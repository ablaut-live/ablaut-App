// Entry point for the App Store screenshots, not part of the app.
//
// Shows one real screen, filled with sample data. Which one comes from a small
// local web server, because Dart cannot see the environment on iOS. The same
// server's log tells the workflow when the screen is ready. The API is mocked;
// the player joins a local LiveKit server. Built and driven by .github/workflows/app-store-screenshots.yml.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ablaut_app/main.dart';
import 'package:ablaut_app/models/public_channel.dart';
import 'package:ablaut_app/screens/event_channels_screen.dart';
import 'package:ablaut_app/screens/favorites_screen.dart';
import 'package:ablaut_app/screens/player_screen.dart';
import 'package:ablaut_app/screens/speaker_screen.dart';
import 'package:ablaut_app/services/ablaut_audio_service.dart';
import 'package:ablaut_app/services/favorites_service.dart';
import 'package:ablaut_app/services/listener_link_parser.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _server = 'https://live.example.org';
const _event = 'Harbour City Conference';
const _slug = 'harbour-city';
const _channels = [
  ('English', 'en', 'English'),
  ('Deutsch', 'de', 'German'),
  ('Français', 'fr', 'French'),
  ('Español', 'es', 'Spanish'),
  ('Português', 'pt', 'Portuguese'),
  ('Українська', 'uk', 'Ukrainian'),
];

late final Map<String, dynamic> _config;

Future<Map<String, dynamic>> _loadConfig() async {
  final uri = Uri.parse('http://127.0.0.1:8099/config.json');
  final response = await (await HttpClient().getUrl(uri)).close();
  final body = await response.transform(utf8.decoder).join();
  return jsonDecode(body) as Map<String, dynamic>;
}

/// Leaves a line in the web server's log; the answer itself is a 404.
Future<void> _report(String result) async {
  final uri = Uri.parse('http://127.0.0.1:8099/$result');
  await (await (await HttpClient().getUrl(uri)).close()).drain<void>();
}

/// Waits until the player is connected, or gives up after a minute.
Future<bool> _playerConnected() async {
  final player = AblautAudioService.instance.webRtcController;
  for (var i = 0; i < 60; i++) {
    if (player.snapshot.livekitRoomConnected) return true;
    await Future<void>.delayed(const Duration(seconds: 1));
  }
  return false;
}

Map<String, Object?> _channel((String, String, String) c) => {
      'name': c.$1,
      'slug': c.$2,
      'languageCode': c.$2,
      'languageLabel': c.$3,
      'listenerTokenMode': 'public',
      'webrtcEnabled': true,
      'speakerPageEnabled': true,
    };

final _context = PublicChannelContext.fromJson({
  'access': {'listenerTokenMode': 'public'},
  'event': {'title': _event, 'slug': _slug},
  'channel': _channel(_channels[1]),
  'livekit': {'roomName': 'demo', 'tokenEndpoint': '', 'url': ''},
});

Future<http.Response> _answer(http.Request request) async {
  final body = request.url.path.endsWith('listener-token')
      ? {
          'url': 'ws://127.0.0.1:7880',
          'token': _config['token'],
        }
      : {
          'access': <String, Object?>{},
          'event': {'title': _event, 'slug': _slug},
          'channels': _channels.map(_channel).toList(),
        };
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<void> _seedFavorites() async {
  await (await SharedPreferences.getInstance()).clear();
  const favorites = FavoritesService();
  await favorites.addFavorite(
    name: 'Sunday Service - English',
    url: '$_server/listen/sunday-service/en',
  );
  await favorites.addFavorite(
    name: 'City Council - Français',
    url: '$_server/listen/city-council/fr',
  );
  for (final c in [_channels[1], _channels[2]]) {
    await favorites.addFavorite(
      name: '$_event - ${c.$1}',
      url: '$_server/listen/$_slug/${c.$2}',
    );
  }
  await favorites.addFavorite(name: _event, url: '$_server/listen/$_slug');
}

Future<void> _open(String shot) async {
  final navigator = _navigator();
  final listen = ListenerLinkParser.parse('$_server/listen/$_slug/de');
  final screen = switch (shot) {
    'channels' => EventChannelsScreen(
        link: ListenerLinkParser.parse('$_server/listen/$_slug'),
      ),
    'player' => PlayerScreen(link: listen, channelContext: _context),
    'favorites' => const FavoritesScreen(),
    'speaker' => SpeakerScreen(
        link: ListenerLinkParser.parse('$_server/speak/$_slug/de'),
        channelContext: _context,
      ),
    _ => null,
  };
  if (screen == null) return;
  unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => screen)));
  if (shot == 'player') {
    await AblautAudioService.instance.webRtcController
        .connect(link: listen, channelContext: _context);
  }
}

NavigatorState _navigator() {
  NavigatorState? found;
  void visit(Element element) {
    if (element is StatefulElement && element.state is NavigatorState) {
      found ??= element.state as NavigatorState;
    }
    if (found == null) element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visit);
  return found!;
}

void main() {
  http.runWithClient(() async {
    WidgetsFlutterBinding.ensureInitialized();
    WidgetsApp.debugAllowBannerOverride = false;
    _config = await _loadConfig();
    await AblautAudioService.instance.initialize();
    await _seedFavorites();
    runApp(const AblautApp());
    await WidgetsBinding.instance.endOfFrame;
    final shot = _config['shot'] as String;
    await _open(shot);
    final ok = shot != 'player' || await _playerConnected();
    // Lets images, page transitions and the version number settle.
    await Future<void>.delayed(const Duration(seconds: 8));
    await _report(ok ? 'ready' : 'failed');
  }, () => MockClient(_answer));
}
