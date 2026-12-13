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
  });

  test('displays without scheme or trailing slash', () {
    expect(displayServerUrl('https://notes.example.com/'), 'notes.example.com');
    expect(displayServerUrl('http://10.0.0.2:8787'), '10.0.0.2:8787');
  });
}
