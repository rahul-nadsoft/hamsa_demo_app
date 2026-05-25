import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hamsa_voice_flutter/hamsa_voice_flutter.dart';
import '../services/share_link_service.dart';
import '../models/share_link_resolution.dart';
import '../config/app_config.dart';

// UI-specific connection status mapping
enum ConnectionStatus { disconnected, connecting, connected, error }

class VoiceAgentState {
  final ConnectionStatus status;
  final String? errorMessage;
  final bool isMicMuted;
  final bool isAgentSpeaking;
  final bool isPaused;
  final bool isSpeakerOn;
  final double volume;

  /// The active tool call from the Render Engine, if any.
  /// null = no tool overlay to show.
  final HamsaToolCall? activeToolCall;

  /// Whether this session was started in interactive mode.
  final bool isInteractive;

  /// Resolved agent name from the share link.
  final String? agentName;

  VoiceAgentState({
    this.status = ConnectionStatus.disconnected,
    this.errorMessage,
    this.isMicMuted = false,
    this.isAgentSpeaking = false,
    this.isPaused = false,
    this.isSpeakerOn = false,
    this.volume = 1.0,
    this.activeToolCall,
    this.isInteractive = false,
    this.agentName,
  });

  VoiceAgentState copyWith({
    ConnectionStatus? status,
    String? errorMessage,
    bool? isMicMuted,
    bool? isAgentSpeaking,
    bool? isPaused,
    bool? isSpeakerOn,
    double? volume,
    HamsaToolCall? activeToolCall,
    bool clearToolCall = false,
    bool? isInteractive,
    String? agentName,
  }) {
    return VoiceAgentState(
      status: status ?? this.status,
      errorMessage: errorMessage,
      isMicMuted: isMicMuted ?? this.isMicMuted,
      isAgentSpeaking: isAgentSpeaking ?? this.isAgentSpeaking,
      isPaused: isPaused ?? this.isPaused,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      volume: volume ?? this.volume,
      activeToolCall: clearToolCall ? null : (activeToolCall ?? this.activeToolCall),
      isInteractive: isInteractive ?? this.isInteractive,
      agentName: agentName ?? this.agentName,
    );
  }
}

class VoiceAgentNotifier extends Notifier<VoiceAgentState> {
  HamsaVoiceAgent? _agent;

  // Expose logs for the UI
  List<HamsaApiLog> get apiLogs => _agent?.apiLogs ?? [];

  final _shareLinkService = ShareLinkService();

  @override
  VoiceAgentState build() {
    ref.onDispose(() {
      _agent?.stop();
    });
    return VoiceAgentState();
  }

  /// Primary entry point — accepts a share link token or URL.
  /// Resolves it, auto-detects interactive mode, and starts the call.
  Future<void> connectWithShareToken(String tokenOrUrl) async {
    state = state.copyWith(
      status: ConnectionStatus.connecting,
      errorMessage: null,
    );
    try {
      // Extract bare token from full URL if needed
      final token = _extractToken(tokenOrUrl);
      final resolved = await _shareLinkService.resolve(token);
      // Spec: `apiKey` from the resolution is a calls-only scoped key.
      // Use it (not the share-link token) for participant-token + conversation-init auth.
      await connect(
        resolved.apiKey,
        resolved.agentId,
        interactiveAgent: resolved.branding.interactiveAgent,
        agentName: resolved.agentName,
      );
    } on ShareLinkNotFoundException {
      state = state.copyWith(
        status: ConnectionStatus.error,
        errorMessage: 'Share link not found or has been revoked.',
      );
    } catch (e) {
      state = state.copyWith(
        status: ConnectionStatus.error,
        errorMessage: 'Failed to resolve link: $e',
      );
    }
  }

  /// Extracts the bare token from a full publish URL or bare token string.
  String _extractToken(String input) {
    final trimmed = input.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null) {
        final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
        if (segments.isNotEmpty) return segments.last;
      }
    }
    return trimmed;
  }

  Future<void> connect(
    String apiKey,
    String agentId, {
    bool interactiveAgent = false,
    String? agentName,
  }) async {
    state = state.copyWith(
      status: ConnectionStatus.connecting,
      errorMessage: null,
      isInteractive: interactiveAgent,
      agentName: agentName,
    );

    _agent = HamsaVoiceAgent(apiKey: apiKey, config: appConfig);

    // ── Connection status ──────────────────────────────────────────────────
    _agent!.onConnectionStatusChanged = (sdkStatus) {
      if (sdkStatus == HamsaConnectionStatus.connected) {
        state = state.copyWith(status: ConnectionStatus.connected);
      } else if (sdkStatus == HamsaConnectionStatus.disconnected) {
        if (state.status != ConnectionStatus.error) {
          state = state.copyWith(
            status: ConnectionStatus.disconnected,
            clearToolCall: true,
          );
        }
      } else if (sdkStatus == HamsaConnectionStatus.error) {
        state = state.copyWith(
          status: ConnectionStatus.error,
          clearToolCall: true,
        );
      }
    };

    // ── Agent speaking state ───────────────────────────────────────────────
    _agent!.onAgentStateChanged = (agentState) {
      state = state.copyWith(
        isAgentSpeaking: agentState == HamsaAgentState.speaking,
      );
    };

    // ── Errors ────────────────────────────────────────────────────────────
    _agent!.onError = (error) {
      String userMessage = error;
      if (error.contains('Balance is insufficient')) {
        userMessage = 'Insufficient Balance: Please recharge your Hamsa AI account.';
      } else if (error.contains('401')) {
        userMessage = 'Invalid API Key: Please check your credentials.';
      }
      state = state.copyWith(
        errorMessage: userMessage,
        status: ConnectionStatus.error,
        clearToolCall: true,
      );
    };

    // ── Interactive tool calls ─────────────────────────────────────────────
    if (interactiveAgent) {
      _agent!.onToolCall = (toolCall) {
        print('=====================================================');
        print('🔔 TOOL CALLED BY AGENT: ${toolCall.name}');
        print('🔔 ARGUMENTS: ${toolCall.args}');
        print('=====================================================');
        
        if (toolCall.name == 'dismiss_tool_ui') {
          // Clear the overlay — no UI to show
          state = state.copyWith(clearToolCall: true);
        } else {
          // show_info and all blocking tools: set as active
          state = state.copyWith(activeToolCall: toolCall);
        }
      };
    }


    try {
      await _agent!.start(agentId, interactiveAgent: interactiveAgent);
      state = state.copyWith(isSpeakerOn: _agent!.isSpeakerphoneOn);
    } catch (e) {
      // error is handled via onError callback
    }
  }

  Future<void> disconnect() async {
    await _agent?.stop();
    state = VoiceAgentState();
  }

  /// Submit the user's result for the active tool call and dismiss the overlay.
  void submitToolResult(Map<String, dynamic> result) {
    final callId = state.activeToolCall?.callId;
    if (callId == null) return;
    _agent?.resolveToolCall(callId, result);
    state = state.copyWith(clearToolCall: true);
  }

  Future<void> toggleMute() async {
    final newMutedState = !state.isMicMuted;
    await _agent?.setMuted(newMutedState);
    state = state.copyWith(isMicMuted: newMutedState);
  }

  Future<void> togglePause() async {
    if (state.isPaused) {
      await _agent?.resume();
    } else {
      await _agent?.pause();
    }
    state = state.copyWith(isPaused: !state.isPaused);
  }

  Future<void> toggleSpeaker() async {
    final newState = !state.isSpeakerOn;
    await _agent?.setSpeakerphoneOn(newState);
    state = state.copyWith(isSpeakerOn: newState);
  }

  void setVolume(double volume) {
    _agent?.setVolume(volume);
    state = state.copyWith(volume: volume);
  }

  void sendDTMF(String digit) {
    _agent?.sendDTMF(digit);
  }
}

final voiceAgentProvider =
    NotifierProvider<VoiceAgentNotifier, VoiceAgentState>(() {
  return VoiceAgentNotifier();
});
