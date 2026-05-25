import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:math' as math;
import 'providers/voice_agent_provider.dart';
import 'screens/api_logs_screen.dart';
import 'widgets/interactive_ui.dart';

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

// ai chatting Orb Animation Painter
class OrbPainter extends CustomPainter {
  final double animValue;
  final bool isActive;
  final Color baseColor;

  OrbPainter({required this.animValue, required this.isActive, required this.baseColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    if (isActive) {
      // outer glow rings
      for (int i = 3; i >= 0; i--) {
        final ringProgress = (animValue + i * 0.25) % 1.0;
        final ringRadius = maxRadius * (0.5 + ringProgress * 0.5);
        final opacity = (1.0 - ringProgress) * 0.3;

        final ringPaint = Paint()
          ..color = baseColor.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawCircle(center, ringRadius, ringPaint);
      }
    }

    // core glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          baseColor.withValues(alpha: isActive ? 0.9 : 0.4),
          baseColor.withValues(alpha: isActive ? 0.5 : 0.15),
          Colors.transparent,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius));
    canvas.drawCircle(center, maxRadius, glowPaint);

    // inner core
    final corePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: isActive ? 0.9 : 0.4),
          baseColor.withValues(alpha: isActive ? 0.7 : 0.3),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius * 0.3));
    final coreRadius = maxRadius * 0.3 * (isActive ? (0.85 + 0.15 * math.sin(animValue * 2 * math.pi)) : 1.0);
    canvas.drawCircle(center, coreRadius, corePaint);
  }

  @override
  bool shouldRepaint(OrbPainter oldDelegate) =>
      oldDelegate.animValue != animValue || oldDelegate.isActive != isActive;
}

// orb Widget
class AnimatedOrb extends StatefulWidget {
  final bool isActive;
  final Color color;

  const AnimatedOrb({super.key, required this.isActive, required this.color});

  @override
  State<AnimatedOrb> createState() => _AnimatedOrbState();
}

class _AnimatedOrbState extends State<AnimatedOrb> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: const Size(220, 220),
          painter: OrbPainter(
            animValue: _controller.value,
            isActive: widget.isActive,
            baseColor: widget.color,
          ),
        );
      },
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
    const testAgentId = '29bdaff5-ae7d-43d6-aaf0-907d351f7fe3';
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

  /// Wraps the regular call panel with the interactive overlay on top.
  Widget _buildInteractiveCallPanel(VoiceAgentState voiceState) {
    return Stack(
      children: [
        _buildCallPanel(voiceState),
        if (voiceState.isInteractive)
          InteractiveOverlay(
            toolCall: voiceState.activeToolCall,
            onResult: (result) {
              ref.read(voiceAgentProvider.notifier).submitToolResult(result);
            },
          ),
      ],
    );
  }

  Widget _buildCallPanel(VoiceAgentState voiceState) {
    final isConnecting = voiceState.status == ConnectionStatus.connecting;
    final isAgentSpeaking = voiceState.isAgentSpeaking;
    final orbColor = isConnecting
        ? const Color(0xFF4F8FFF)
        : isAgentSpeaking
            ? const Color(0xFF7B4FFF)
            : const Color(0xFF4FD1FF);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 10),
                // Orb
                SizedBox(
                  height: 160,
                  width: 160,
                  child: AnimatedOrb(
                    isActive: isAgentSpeaking && !isConnecting,
                    color: orbColor,
                  ),
                ),
                const SizedBox(height: 16),

                // agent state label
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    isConnecting
                        ? 'Initializing...'
                        : voiceState.isPaused
                            ? 'Conversation Paused'
                            : isAgentSpeaking
                                ? 'Agent is speaking'
                                : 'Agent is listening',
                    key: ValueKey(isConnecting ? 0 : voiceState.isPaused ? 3 : isAgentSpeaking ? 1 : 2),
                    style: TextStyle(
                      color: isConnecting
                          ? const Color(0xFF7B7BA0)
                          : voiceState.isPaused
                              ? Colors.orangeAccent
                              : isAgentSpeaking
                                  ? const Color(0xFFAA88FF)
                                  : const Color(0xFF4FD1FF),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                if (!isConnecting) ...[
                  // main Controls Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton(
                        icon: voiceState.isMicMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                        label: voiceState.isMicMuted ? 'Unmute' : 'Mute',
                        color: voiceState.isMicMuted ? Colors.redAccent.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.05),
                        iconColor: voiceState.isMicMuted ? Colors.redAccent : Colors.white70,
                        onTap: () => ref.read(voiceAgentProvider.notifier).toggleMute(),
                      ),
                      _buildControlButton(
                        icon: voiceState.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                        label: voiceState.isPaused ? 'Resume' : 'Pause',
                        color: voiceState.isPaused ? const Color(0xFF4FFF8F).withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.05),
                        iconColor: voiceState.isPaused ? const Color(0xFF4FFF8F) : Colors.white70,
                        onTap: () => ref.read(voiceAgentProvider.notifier).togglePause(),
                      ),
                      _buildControlButton(
                        icon: voiceState.isSpeakerOn ? Icons.volume_up_rounded : Icons.phone_android_rounded,
                        label: voiceState.isSpeakerOn ? 'Speaker' : 'Earpiece',
                        color: voiceState.isSpeakerOn ? const Color(0xFF7B4FFF).withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.05),
                        iconColor: voiceState.isSpeakerOn ? const Color(0xFF7B4FFF) : Colors.white70,
                        onTap: () => ref.read(voiceAgentProvider.notifier).toggleSpeaker(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // volume Slider
                  Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.volume_mute, size: 12, color: Color(0xFF5C5C7A)),
                          Expanded(
                            child: SliderTheme(
                              data: SliderThemeData(
                                trackHeight: 2,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                                activeTrackColor: const Color(0xFF7B4FFF),
                                inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                                thumbColor: Colors.white,
                              ),
                              child: Slider(
                                value: voiceState.volume,
                                onChanged: (val) => ref.read(voiceAgentProvider.notifier).setVolume(val),
                              ),
                            ),
                          ),
                          const Icon(Icons.volume_up, size: 12, color: Color(0xFF5C5C7A)),
                        ],
                      ),
                      const Text('Agent Volume', style: TextStyle(color: Color(0xFF5C5C7A), fontSize: 9)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Dialer Section — hidden for now
                  // const Text(
                  //   'DIAL PAD (DTMF)',
                  //   style: TextStyle(color: Color(0xFF5C5C7A), fontSize: 9, letterSpacing: 2, fontWeight: FontWeight.bold),
                  // ),
                  // const SizedBox(height: 12),
                  // _buildDialPad(),
                  // const SizedBox(height: 20),
                ],
              ],
            ),
          ),
        ),
        // persistent Hang Up Button at the bottom
        Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, const Color(0xFF0A0A14).withValues(alpha: 0.8)],
            ),
          ),
          child: _buildControlButton(
            icon: Icons.call_end_rounded,
            label: 'Hang Up',
            color: const Color(0xFFFF3B55),
            iconColor: Colors.white,
            size: 60,
            iconSize: 26,
            shadow: const Color(0xFFFF3B55),
            onTap: _disconnect,
          ),
        ),
      ],
    );
  }

  Widget _buildDialPad() {
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];
    return Container(
      width: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
      ),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.4,
        ),
        itemCount: keys.length,
        itemBuilder: (context, index) {
          return InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              ref.read(voiceAgentProvider.notifier).sendDTMF(keys[index]);
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                keys[index],
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color iconColor,
    required VoidCallback onTap,
    double size = 50,
    double iconSize = 20,
    Color? shadow,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        onTap();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: shadow != null
                  ? [
                      BoxShadow(
                        color: shadow.withValues(alpha: 0.3),
                        blurRadius: 12,
                        spreadRadius: 1,
                        offset: const Offset(0, 4),
                      )
                    ]
                  : [],
            ),
            child: Icon(icon, color: iconColor, size: iconSize),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF5C5C7A),
              fontSize: 9,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
