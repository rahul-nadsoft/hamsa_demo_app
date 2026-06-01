import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hamsa_voice_flutter/hamsa_voice_flutter.dart';
import '../services/share_link_service.dart';
import '../models/share_link_resolution.dart';
import '../config/app_config.dart';
import '../constants/render_engine_constants.dart';
// UI-specific connection status mapping
enum ConnectionStatus { disconnected, connecting, connected, error }

class VoiceAgentState {
  final ConnectionStatus status;
  final String? errorMessage;
  final bool isMicMuted;
  final HamsaAgentState agentState;
  final bool isPaused;
  final bool isSpeakerOn;
  final double volume;

  /// The queue of active tool calls from the Render Engine.
  final List<HamsaToolCall> toolCalls;
  /// The index of the currently active tool call in the queue.
  final int currentToolIndex;

  /// Whether this session was started in interactive mode.
  final bool isInteractive;

  /// Resolved agent name from the share link.
  final String? agentName;

  /// The active transcription context sent by the agent.
  final String? agentContext;

  VoiceAgentState({
    this.status = ConnectionStatus.disconnected,
    this.errorMessage,
    this.isMicMuted = false,
    this.agentState = HamsaAgentState.idle,
    this.isPaused = false,
    this.isSpeakerOn = false,
    this.volume = 1.0,
    this.toolCalls = const [],
    this.currentToolIndex = 0,
    this.isInteractive = false,
    this.agentName,
    this.agentContext,
  });

  VoiceAgentState copyWith({
    ConnectionStatus? status,
    String? errorMessage,
    bool? isMicMuted,
    HamsaAgentState? agentState,
    bool? isPaused,
    bool? isSpeakerOn,
    double? volume,
    List<HamsaToolCall>? toolCalls,
    int? currentToolIndex,
    bool clearToolCalls = false,
    bool? isInteractive,
    String? agentName,
    String? agentContext,
    bool clearContext = false,
  }) {
    return VoiceAgentState(
      status: status ?? this.status,
      errorMessage: errorMessage,
      isMicMuted: isMicMuted ?? this.isMicMuted,
      agentState: agentState ?? this.agentState,
      isPaused: isPaused ?? this.isPaused,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      volume: volume ?? this.volume,
      toolCalls: clearToolCalls ? [] : (toolCalls ?? this.toolCalls),
      currentToolIndex: clearToolCalls ? 0 : (currentToolIndex ?? this.currentToolIndex),
      isInteractive: isInteractive ?? this.isInteractive,
      agentName: agentName ?? this.agentName,
      agentContext: clearContext ? null : (agentContext ?? this.agentContext),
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
            clearToolCalls: true,
          );
        }
      } else if (sdkStatus == HamsaConnectionStatus.error) {
        state = state.copyWith(
          status: ConnectionStatus.error,
          clearToolCalls: true,
        );
      }
    };

    // ── Agent speaking state ───────────────────────────────────────────────
    _agent!.onAgentStateChanged = (agentState) {
      state = state.copyWith(agentState: agentState);
    };

    // ── Agent transcription context ─────────────────────────────────────────
    _agent!.onAgentContextReceived = (contextText) {
      state = state.copyWith(agentContext: contextText);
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
        clearToolCalls: true,
      );
    };

    // ── Interactive tool calls ─────────────────────────────────────────────
    if (interactiveAgent) {
      _agent!.onToolCall = (toolCall) {
        print('=====================================================');
        print('🔔 TOOL CALLED BY AGENT: ${toolCall.name}');
        print('🔔 ARGUMENTS: ${toolCall.args}');
        print('=====================================================');
        
        if (toolCall.name == 'dismiss_tool_ui' || toolCall.name == 'clear_queue') {
          // Clear the overlay — no UI to show
          state = state.copyWith(clearToolCalls: true, clearContext: true);
        } else {
          // Deduplicate: ignore if we already have this exact tool in the queue
          final isDuplicate = state.toolCalls.any((t) => t.name == toolCall.name && t.args.toString() == toolCall.args.toString());
          if (!isDuplicate) {
            // Append to queue
            state = state.copyWith(toolCalls: [...state.toolCalls, toolCall]);
          }
        }
      };
    }


    try {
      final Map<String, dynamic>? customParams = interactiveAgent
          ? {
              'render-agent': 'true',
              'render-agent-tools': RenderEngineConstants.toolsJson,
              'render-agent-system-prompt': RenderEngineConstants.systemPrompt,
              'render-engine': 'true',
              'render-engine-tools': RenderEngineConstants.toolsJson,
              'render-engine-system-prompt': RenderEngineConstants.systemPrompt,
            }
          : null;

      await _agent!.start(
        agentId,
        customParams: customParams,
        customTools: interactiveAgent ? RenderEngineConstants.voiceAgentTools : null,
      );
      state = state.copyWith(isSpeakerOn: _agent!.isSpeakerphoneOn);
    } catch (e) {
      // error is handled via onError callback
    }
  }

  Future<void> disconnect() async {
    await _agent?.stop();
    state = VoiceAgentState();
  }

  /// Submit the user's result for the active tool call and advance to the next.
  void submitToolResult(Map<String, dynamic> result) {
    if (_agent == null || state.toolCalls.isEmpty || state.currentToolIndex >= state.toolCalls.length) return;
    
    final currentCall = state.toolCalls[state.currentToolIndex];
    _agent!.resolveToolCall(currentCall.callId, result);

    // ── Voice Mirror ──────────────────────────────────────────────────────────
    String? mirrorLine;
    final String toolName = currentCall.name;
    final Map<String, dynamic> args = currentCall.args;
    final String? title = (args['title'] ?? args['question']) as String?;

    String fmt(String value) => (title != null && title.trim().isNotEmpty) ? '${title.trim()}: $value' : value;

    if (toolName == 'show_options') {
      final label = (result['selected_label'] ?? result['selected_id']) as String?;
      if (label != null) mirrorLine = fmt(label);
    } else if (toolName == 'ask_yes_no') {
      final ans = (result['chosen_label'] ?? result['answer']) as String?;
      if (ans != null) mirrorLine = fmt(ans);
    } else if (toolName == 'confirm_data') {
      final bool confirmed = result['confirmed'] == true;
      final List fields = result['fields'] as List? ?? [];
      final bits = fields.map((f) => '${f['label']}: ${f['value']}').join(', ');
      if (!confirmed) {
        final rejectedField = result['rejected_field'] as String?;
        if (rejectedField != null) {
          mirrorLine = 'I clicked Edit on the "$rejectedField" field. It is incorrect. Please ask me for my correct $rejectedField.';
        } else {
          mirrorLine = 'I rejected the confirmation — one or more of these details is wrong. Please ask me which field to correct. The fields shown were: $bits';
        }
      } else {
        mirrorLine = 'I confirm $bits';
      }
      if (mirrorLine.length > 480) {
        mirrorLine = '${mirrorLine.substring(0, 480)}…';
      }
    } else if (toolName == 'enter_number' || toolName == 'enter_text' || toolName == 'pick_date') {
      final val = result['value'] as String?;
      if (val != null && val.trim().isNotEmpty) {
        mirrorLine = fmt(val.trim());
      }
    }

    if (mirrorLine != null && mirrorLine.isNotEmpty) {
      _agent!.sendInput(mirrorLine);
    }
    // ──────────────────────────────────────────────────────────────────────────
    
    if (state.currentToolIndex + 1 < state.toolCalls.length) {
      // Move to next tool in the carousel
      state = state.copyWith(currentToolIndex: state.currentToolIndex + 1);
    } else {
      // All done, hide the UI
      state = state.copyWith(clearToolCalls: true);
    }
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
