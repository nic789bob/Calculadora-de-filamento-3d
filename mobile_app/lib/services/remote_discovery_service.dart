// Servicio de autodescubrimiento cifrado en la nube para encontrar el PC Principal desde cualquier red.
// Verifica la firma HMAC-SHA256 y descifra (SHA-256 CTR) la URL HTTPS publicada por el backend.
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class DiscoveredServer {
  final String url;
  final String host;
  final int timestamp;

  const DiscoveredServer({
    required this.url,
    required this.host,
    required this.timestamp,
  });
}

/// Descubre automáticamente el enlace HTTPS actual de Cloudflare del PC Principal.
class RemoteDiscoveryService {
  static const String _ntfyBase = 'https://ntfy.sh';
  static const String _tokenPrefix = 'D3DM1:';

  /// Deriva exactamente el mismo identificador de canal opaco que el backend Node.js.
  static String deriveTopic(String remoteKey) {
    final clean = remoteKey.trim();
    final digest = sha256.convert(utf8.encode('distrito3d:movil:rendezvous:v1:$clean')).toString();
    return 'd3dm_${digest.substring(0, 28)}';
  }

  static Uint8List _generateKeystream(List<int> encKey, List<int> nonce, int length) {
    final out = Uint8List(length);
    int offset = 0;
    int counter = 0;
    final ctrBytes = ByteData(4);

    while (offset < length) {
      ctrBytes.setUint32(0, counter, Endian.big);
      final input = <int>[
        ...encKey,
        ...nonce,
        ctrBytes.getUint8(0),
        ctrBytes.getUint8(1),
        ctrBytes.getUint8(2),
        ctrBytes.getUint8(3),
      ];
      final block = sha256.convert(input).bytes;
      final copyLen = (length - offset) < block.length ? (length - offset) : block.length;
      for (int i = 0; i < copyLen; i++) {
        out[offset + i] = block[i];
      }
      offset += copyLen;
      counter += 1;
    }
    return out;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Valida la firma HMAC-SHA256 y descifra el token recibido del canal privado.
  static DiscoveredServer? decryptToken(String token, String remoteKey) {
    final txt = token.trim();
    if (!txt.startsWith(_tokenPrefix)) return null;

    try {
      final b64 = base64Url.normalize(txt.substring(_tokenPrefix.length));
      final raw = base64Url.decode(b64);
      if (raw.length < 16 + 32 + 2) return null;

      final nonce = raw.sublist(0, 16);
      final tag = raw.sublist(16, 48);
      final cipher = raw.sublist(48);

      final clean = remoteKey.trim();
      final encKey = sha256.convert(utf8.encode('enc:movil:$clean')).bytes;
      final macKey = sha256.convert(utf8.encode('mac:movil:$clean')).bytes;

      final expectedTag = Hmac(sha256, macKey).convert(<int>[...nonce, ...cipher]).bytes;
      if (!_constantTimeEquals(tag, expectedTag)) return null;

      final ks = _generateKeystream(encKey, nonce, cipher.length);
      final plainBytes = Uint8List(cipher.length);
      for (int i = 0; i < cipher.length; i++) {
        plainBytes[i] = cipher[i] ^ ks[i];
      }

      final decoded = jsonDecode(utf8.decode(plainBytes));
      if (decoded is! Map<String, dynamic>) return null;

      final url = (decoded['url'] ?? '').toString().trim();
      if (!url.startsWith('https://') && !url.startsWith('http://')) return null;

      return DiscoveredServer(
        url: url.endsWith('/') ? url.substring(0, url.length - 1) : url,
        host: (decoded['host'] ?? '').toString(),
        timestamp: (decoded['ts'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  /// Consulta el canal cifrado privado en la nube y devuelve la URL HTTPS más reciente del PC Principal.
  static Future<DiscoveredServer?> discover(
    String remoteKey, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final cleanKey = remoteKey.trim();
    if (cleanKey.isEmpty) return null;

    final topic = deriveTopic(cleanKey);
    final uri = Uri.parse('$_ntfyBase/$topic/json?poll=1&since=all');
    final httpClient = client ?? http.Client();

    try {
      final response = await httpClient
          .get(uri, headers: const {'Accept': 'application/x-ndjson, text/plain'})
          .timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }

      final lines = utf8.decode(response.bodyBytes).split('\n');
      DiscoveredServer? latest;

      for (final line in lines.reversed) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        try {
          final event = jsonDecode(trimmed);
          if (event is! Map<String, dynamic>) continue;
          if (event['event'] != 'message') continue;
          final msg = (event['message'] ?? '').toString();
          final parsed = decryptToken(msg, cleanKey);
          if (parsed != null) {
            if (latest == null || parsed.timestamp >= latest.timestamp) {
              latest = parsed;
            }
          }
        } catch (_) {
          continue;
        }
      }

      return latest;
    } catch (_) {
      return null;
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }
}
