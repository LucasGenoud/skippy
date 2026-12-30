import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/util/server_address.dart';

void main() {
  test('reads a typed address, a bare host, or a pasted link', () {
    expect(serverCandidates(' https://Notes.Example.com/ '), [
      'https://notes.example.com',
    ]);
    expect(serverCandidates('notes.example.com'), [
      'https://notes.example.com',
      'http://notes.example.com',
    ]);
    expect(serverCandidates('http://localhost:8787'), [
      'http://localhost:8787',
    ]);
    // A link to a page on the server tries the origin before the sub-path.
    expect(serverCandidates('notes.example.com/s/8f2a?x=1#top'), [
      'https://notes.example.com',
      'https://notes.example.com/s/8f2a',
      'http://notes.example.com',
      'http://notes.example.com/s/8f2a',
    ]);
  });

  test('refuses what cannot be a server address', () {
    expect(serverCandidates(''), isEmpty);
    expect(serverCandidates('ftp://example.com'), isEmpty);
    expect(serverCandidates('https://'), isEmpty);
    expect(serverCandidates('not a host'), isEmpty);
    for (final typo in [
      'notes',
      'me@example.com',
      'notes..example.com',
      'notes.example.',
      '-notes.example.com',
      '1.2.3',
      'example.com:99999',
      r'https://exa$mple.com',
    ]) {
      expect(serverCandidates(typo), isEmpty, reason: typo);
    }
  });

  test('takes a machine on the local network, with its port', () {
    expect(serverCandidates('localhost'), [
      'https://localhost',
      'http://localhost',
    ]);
    expect(serverCandidates('nas:8787'), [
      'https://nas:8787',
      'http://nas:8787',
    ]);
    expect(serverCandidates('http://nas'), ['http://nas']);
    expect(serverCandidates('192.168.1.10:8787'), [
      'https://192.168.1.10:8787',
      'http://192.168.1.10:8787',
    ]);
    expect(serverCandidates('http://[::1]:8787'), ['http://[::1]:8787']);
  });

  test('displays without scheme or trailing slash', () {
    expect(displayServerUrl('https://notes.example.com/'), 'notes.example.com');
    expect(displayServerUrl('http://10.0.0.2:8787'), '10.0.0.2:8787');
  });
}
