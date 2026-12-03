import 'dart:convert';
import 'dart:typed_data';

/// Bump when the wire format changes. Both phones must match exactly.
const int kLinkProtocolVersion = 1;
const String kLinkServiceId = 'app.shla.link';

/// One JSON envelope per payload. Max Nearby bytes payload is ~32 KB, so
/// avatars bigger than [kMaxAvatarChars] are not sent.
const int kMaxAvatarChars = 20000;

class LinkMessage {
  /// hello | welcome | game | bye
  final String type;
  final Map<String, dynamic> body;
  const LinkMessage(this.type, [this.body = const {}]);

  Uint8List encode() => Uint8List.fromList(
    utf8.encode(jsonEncode({'v': kLinkProtocolVersion, 't': type, 'b': body})),
  );

  /// Returns null for anything that is not a well-formed envelope.
  static LinkMessage? decode(Uint8List bytes) {
    try {
      final m = jsonDecode(utf8.decode(bytes));
      if (m is! Map || m['t'] is! String) return null;
      final b = m['b'];
      return _Versioned(
        m['t'] as String,
        b is Map ? Map<String, dynamic>.from(b) : const {},
        m['v'] is int ? m['v'] as int : -1,
      );
    } catch (_) {
      return null;
    }
  }

  int get version => kLinkProtocolVersion;
}

class _Versioned extends LinkMessage {
  final int v;
  const _Versioned(super.type, super.body, this.v);
  @override
  int get version => v;
}
