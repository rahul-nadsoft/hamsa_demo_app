import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/branding.dart';
import '../models/share_link_resolution.dart';

class ShareLinkService {
  static const String _baseUrl =
      'https://api-dev.tryhamsa.com/v1/voice-agents/share-links';

  /// Resolves a share-link token to agent credentials + branding.
  /// Throws [ShareLinkNotFoundException] on 404.
  /// Throws [Exception] on other HTTP errors.
  Future<ShareLinkResolution> resolve(String input) async {
    // Accept either a bare token OR a full publish URL like:
    // https://agents-dev.tryhamsa.com/publish/<token>
    final token = _extractToken(input);

    final url = Uri.parse('$_baseUrl/$token');

    debugPrint('[ShareLink] GET $url');

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Token $token',
        'X-Client-Platform': 'mobile',
        'Accept': '*/*',
      },
    );

    debugPrint('[ShareLink] Status: ${response.statusCode}');
    debugPrint('[ShareLink] Body: ${response.body}');

    if (response.statusCode == 404) {
      throw ShareLinkNotFoundException();
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Failed to resolve share link: HTTP ${response.statusCode}\n${response.body}',
      );
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    // API wraps the payload in a `data` key: { success, message, data: { ... } }
    final data = (json['data'] as Map<String, dynamic>?) ?? json;
    return ShareLinkResolution.fromJson(data);
  }

  /// Extracts the token from either a bare token or a full publish URL.
  String _extractToken(String input) {
    final trimmed = input.trim();
    // If it looks like a URL, take the last path segment.
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null) {
        final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
        if (segments.isNotEmpty) return segments.last;
      }
    }
    return trimmed;
  }
}

class ShareLinkNotFoundException implements Exception {
  @override
  String toString() => 'Share link not found or has been revoked.';
}
