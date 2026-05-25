import 'branding.dart';

/// Result of GET /v2/share-links/{token} — everything needed to start a call.
class ShareLinkResolution {
  final String agentId;
  final String apiKey;
  final String agentName;
  final String? description;
  final Branding branding;

  const ShareLinkResolution({
    required this.agentId,
    required this.apiKey,
    required this.agentName,
    this.description,
    required this.branding,
  });

  factory ShareLinkResolution.fromJson(Map<String, dynamic> json) {
    final brandingJson = json['branding'];
    return ShareLinkResolution(
      agentId: json['agentId'] as String,
      apiKey: json['apiKey'] as String,
      agentName: json['agentName'] as String? ?? '',
      description: json['description'] as String?,
      branding: brandingJson is Map<String, dynamic>
          ? Branding.fromJson(brandingJson)
          : const Branding(),
    );
  }
}
