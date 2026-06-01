import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:math' as math;
import 'package:hamsa_voice_flutter/hamsa_voice_flutter.dart';
import 'providers/voice_agent_provider.dart';
import 'screens/api_logs_screen.dart';
import 'widgets/interactive_ui.dart';
import 'widgets/shader_orb.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const ProviderScope(child: HamsaDemoApp()));
}

class HamsaDemoApp extends StatelessWidget {
  const HamsaDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hamsa Voice',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7B4FFF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const VoiceAgentScreen(),
    );
  }
}

// main Screen
class VoiceAgentScreen extends ConsumerStatefulWidget {
  const VoiceAgentScreen({super.key});

  @override
  ConsumerState<VoiceAgentScreen> createState() => _VoiceAgentScreenState();
}

class _VoiceAgentScreenState extends ConsumerState<VoiceAgentScreen> {
  final _tokenController = TextEditingController();

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final token = _tokenController.text.trim();

    if (token.isEmpty) {
      _showSnack('Please enter a share link or token');
      return;
    }

    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      _showSnack('Microphone permission is required');
      return;
    }

    // ── TEMPORARY HARDCODE FOR UI TESTING ──────────
    const testAgentId = 'e90a3e5e-7691-4d88-af69-79987cfa67fa';
    const testApiKey  = '6f1c2779-02b2-42d5-9604-fce7d0f75643'; // Using previous kiosk key

    ref.read(voiceAgentProvider.notifier).connect(
      testApiKey,
      testAgentId,
      interactiveAgent: true,
      agentName: 'UI Test Agent',
    );
  }

  Future<void> _disconnect() async {
    await ref.read(voiceAgentProvider.notifier).disconnect();
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFF1E1E2E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final voiceState = ref.watch(voiceAgentProvider);
    
    // listen for errors to show a dialog
    ref.listen(voiceAgentProvider, (previous, next) {
      if (next.status == ConnectionStatus.error && next.errorMessage != null) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF1A1A2E),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.error_outline, color: Colors.redAccent),
                SizedBox(width: 10),
                Text('Session Error', style: TextStyle(color: Colors.white)),
              ],
            ),
            content: Text(
              next.errorMessage!,
              style: const TextStyle(color: Color(0xFF7B7BA0)),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  // reset state to go back to connect panel
                  ref.read(voiceAgentProvider.notifier).disconnect();
                },
                child: const Text('OK', style: TextStyle(color: Color(0xFF7B4FFF))),
              ),
            ],
          ),
        );
      }
    });

    final showCallPanel = voiceState.status == ConnectionStatus.connected ||
        voiceState.status == ConnectionStatus.connecting ||
        voiceState.status == ConnectionStatus.error;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A14),
      body: Stack(
        children: [
          Positioned.fill(child: _buildBackground()),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(voiceState),
                // use Expanded to give the child a clear height constraint
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.05),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: showCallPanel
                        ? _buildInteractiveCallPanel(voiceState)
                        : SingleChildScrollView(child: _buildConnectPanel(voiceState)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackground() {
    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0A0A14), Color(0xFF0D0B1F), Color(0xFF0A0A14)],
            ),
          ),
        ),
        Positioned(
          top: -100,
          right: -100,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF7B4FFF).withValues(alpha: 0.08),
            ),
          ),
        ),
        Positioned(
          bottom: -80,
          left: -80,
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF4F8FFF).withValues(alpha: 0.06),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(VoiceAgentState voiceState) {
    final notifier = ref.read(voiceAgentProvider.notifier);
    final hasLogs = notifier.apiLogs.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(
                colors: [Color(0xFF7B4FFF), Color(0xFF4F8FFF)],
              ),
            ),
            child: const Icon(Icons.graphic_eq, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HAMSA VOICE',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
              Text(
                'AI Agent Demo',
                style: TextStyle(
                  color: Color(0xFF7B7BA0),
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const Spacer(),
          // Logs button
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ApiLogsScreen(logs: notifier.apiLogs),
                ),
              );
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white.withValues(alpha: 0.06),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: const Icon(Icons.receipt_long, color: Color(0xFF7B7BA0), size: 18),
                ),
                if (hasLogs)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF7B4FFF),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectPanel(VoiceAgentState voiceState) {
    final isConnecting = voiceState.status == ConnectionStatus.connecting;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Glass card
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: Colors.white.withValues(alpha: 0.04),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Connect to Agent',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Paste a share link or token to start',
                  style: TextStyle(color: Color(0xFF7B7BA0), fontSize: 13),
                ),
                const SizedBox(height: 28),
                _buildInputField(
                  controller: _tokenController,
                  label: 'Share Link or Token',
                  hint: 'https://agents.tryhamsa.com/publish/… or token',
                  icon: Icons.link_rounded,
                ),
                const SizedBox(height: 8),
                // Info hint
                Row(children: [
                  const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7B4FFF), size: 13),
                  const SizedBox(width: 6),
                  const Text(
                    'Interactive mode detected automatically from link',
                    style: TextStyle(color: Color(0xFF7B7BA0), fontSize: 11),
                  ),
                ]),
                if (voiceState.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: Colors.red.withValues(alpha: 0.1),
                      border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            voiceState.errorMessage!,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Connect button
          GestureDetector(
            onTap: isConnecting ? null : _connect,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: isConnecting
                    ? null
                    : const LinearGradient(
                        colors: [Color(0xFF7B4FFF), Color(0xFF4F8FFF)],
                      ),
                color: isConnecting ? const Color(0xFF1E1E2E) : null,
                boxShadow: isConnecting
                    ? []
                    : [
                        BoxShadow(
                          color: const Color(0xFF7B4FFF).withValues(alpha: 0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        )
                      ],
              ),
              child: Center(
                child: isConnecting
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(Color(0xFF7B4FFF)),
                            ),
                          ),
                          SizedBox(width: 12),
                          Text(
                            'Connecting...',
                            style: TextStyle(
                              color: Color(0xFF7B7BA0),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      )
                    : const Text(
                        'Connect to Agent',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          letterSpacing: 0.5,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF9999BB),
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFF3D3D5C), fontSize: 14),
            prefixIcon: Icon(icon, color: const Color(0xFF7B4FFF), size: 20),
            suffixIcon: suffix,
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFF7B4FFF), width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
      ],
    );
  }

  /// Uses a unified column layout for transcription, tools/orb, and pill controls.
  Widget _buildInteractiveCallPanel(VoiceAgentState voiceState) {
    return _buildCallPanel(voiceState);
  }

  Widget _buildCallPanel(VoiceAgentState voiceState) {
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final isConnecting = voiceState.status == ConnectionStatus.connecting;
    final isAgentSpeaking = voiceState.agentState == HamsaAgentState.speaking;
    final orbColor = isConnecting
        ? const Color(0xFF7B4FFF)
        : voiceState.agentState == HamsaAgentState.thinking
            ? const Color(0xFFE5A823) // Yellow/Orange for thinking
            : isAgentSpeaking
                ? const Color(0xFF4FFFB0)
                : const Color(0xFF7B4FFF);

    String agentStatusText = '';
    if (!isConnecting) {
      switch (voiceState.agentState) {
        case HamsaAgentState.listening:
          agentStatusText = 'Listening...';
          break;
        case HamsaAgentState.thinking:
          agentStatusText = 'Thinking...';
          break;
        case HamsaAgentState.speaking:
          agentStatusText = 'Speaking...';
          break;
        case HamsaAgentState.initializing:
          agentStatusText = 'Initializing...';
          break;
        case HamsaAgentState.idle:
        default:
          agentStatusText = 'Idle';
          break;
      }
    }

    return Column(
      children: [
        // Transcription area at the top
        if (voiceState.agentContext != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Text(
              voiceState.agentContext!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF9999BB),
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ),
          
        Expanded(
          child: Center(
            child: voiceState.isInteractive && voiceState.toolCalls.isNotEmpty && voiceState.currentToolIndex < voiceState.toolCalls.length
                ? SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InteractiveOverlay(
                          toolCall: voiceState.toolCalls[voiceState.currentToolIndex],
                          onResult: (result) {
                            ref.read(voiceAgentProvider.notifier).submitToolResult(result);
                          },
                        ),
                        if (voiceState.toolCalls.length > 1) ...[
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(voiceState.toolCalls.length, (index) {
                              final isActive = index == voiceState.currentToolIndex;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                width: isActive ? 24 : 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: isActive ? const Color(0xFFAAAADD) : Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              );
                            }),
                          ),
                        ],
                      ],
                    ),
                  )
                : isConnecting
                    ? const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Color(0xFF7B4FFF)),
                          SizedBox(height: 16),
                          Text('Initializing...', style: TextStyle(color: Color(0xFF7B7BA0))),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(100),
                            child: SizedBox(
                              height: 180,
                              width: 180,
                              child: ShaderOrbWidget(
                                agentState: voiceState.agentState,
                                baseColor: orbColor,
                                audioLevel: voiceState.volume,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Text(
                              agentStatusText,
                              key: ValueKey(agentStatusText),
                              style: TextStyle(
                                color: orbColor.withValues(alpha: 0.8),
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
          ),
        ),

        // Controls pill at the bottom
        AnimatedOpacity(
          opacity: isKeyboardOpen ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 200),
          child: IgnorePointer(
            ignoring: isKeyboardOpen,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2E),
                    borderRadius: BorderRadius.circular(40),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      )
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPillButton(
                        icon: voiceState.isMicMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                        iconColor: voiceState.isMicMuted ? Colors.redAccent : Colors.white,
                        onTap: () => ref.read(voiceAgentProvider.notifier).toggleMute(),
                      ),
                      // Separator
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        height: 24,
                        width: 1,
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                      _buildPillButton(
                        icon: Icons.phone_disabled_rounded,
                        iconColor: const Color(0xFFFF3B55),
                        onTap: _disconnect,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPillButton({
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.05),
        ),
        child: Icon(icon, color: iconColor, size: 24),
      ),
    );
  }

}
