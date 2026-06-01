import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hamsa_voice_flutter/hamsa_voice_flutter.dart';

class ShaderOrbWidget extends StatefulWidget {
  final HamsaAgentState agentState;
  final double audioLevel;
  final Color baseColor;

  const ShaderOrbWidget({
    super.key,
    required this.agentState,
    this.audioLevel = 0.0,
    this.baseColor = const Color(0xFF7B4FFF),
  });

  @override
  State<ShaderOrbWidget> createState() => _ShaderOrbWidgetState();
}

class _ShaderOrbWidgetState extends State<ShaderOrbWidget> with SingleTickerProviderStateMixin {
  FragmentProgram? _program;
  late Ticker _ticker;
  
  double _animationPhase = 0.0;
  double _windPhase = 0.0;
  double _smoothedAudio = 0.0;
  
  double _smoothedAnimSpeed = 0.4;
  double _smoothedWarpPower = 0.26;
  double _smoothedWindSpeed = 0.07;
  double _smoothedBreathePulse = 0.0;

  DateTime? _stateStartTime;
  HamsaAgentState _lastState = HamsaAgentState.idle;

  @override
  void initState() {
    super.initState();
    _loadShader();
    _ticker = createTicker(_onTick);
    _lastState = widget.agentState;
    _stateStartTime = DateTime.now();
  }

  Future<void> _loadShader() async {
    try {
      final program = await FragmentProgram.fromAsset('shaders/orb.frag');
      setState(() {
        _program = program;
        _ticker.start();
      });
    } catch (e) {
      debugPrint("Failed to load orb shader: $e");
    }
  }

  @override
  void didUpdateWidget(ShaderOrbWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.agentState != widget.agentState) {
      _lastState = widget.agentState;
      _stateStartTime = DateTime.now();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double _agentStateToFloat(HamsaAgentState s) {
    if (s == HamsaAgentState.listening) return 1.0;
    if (s == HamsaAgentState.thinking) return 2.0;
    if (s == HamsaAgentState.speaking) return 3.0;
    return 0.0;
  }

  double _agentStateToAnimSpeed(HamsaAgentState s) {
    if (s == HamsaAgentState.speaking) return 2.4;
    if (s == HamsaAgentState.listening) return 1.2;
    if (s == HamsaAgentState.thinking) return 0.6;
    if (s == HamsaAgentState.initializing) return 0.5;
    return 0.4;
  }

  double _agentStateToWarpPower(HamsaAgentState s) {
    if (s == HamsaAgentState.speaking) return 0.5;
    if (s == HamsaAgentState.thinking) return 0.6;
    if (s == HamsaAgentState.listening) return 0.36;
    if (s == HamsaAgentState.initializing) return 0.4;
    return 0.26;
  }

  double _agentStateToWindSpeed(HamsaAgentState s) {
    if (s == HamsaAgentState.speaking) return 0.22;
    if (s == HamsaAgentState.thinking) return 0.09;
    if (s == HamsaAgentState.listening) return 0.12;
    if (s == HamsaAgentState.initializing) return 0.14;
    return 0.07;
  }

  Duration _lastTick = Duration.zero;

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    if (dt <= 0) return;
    
    // Clamp delta time to avoid large jumps if app was paused
    final clampedDt = math.min(dt, 0.1);

    final lerpK = 1.0 - math.exp(-clampedDt * 4.0);
    
    _smoothedAnimSpeed += (_agentStateToAnimSpeed(_lastState) - _smoothedAnimSpeed) * lerpK;
    _smoothedWarpPower += (_agentStateToWarpPower(_lastState) - _smoothedWarpPower) * lerpK;
    _smoothedWindSpeed += (_agentStateToWindSpeed(_lastState) - _smoothedWindSpeed) * lerpK;
    
    final breatheTarget = (_lastState == HamsaAgentState.initializing || _lastState == HamsaAgentState.idle) ? 1.0 : 0.0;
    _smoothedBreathePulse += (breatheTarget - _smoothedBreathePulse) * lerpK;

    // Simulate audio pulse when speaking if true audio is 0 (for demo consistency)
    final nowMs = DateTime.now().millisecondsSinceEpoch / 1000.0;
    final realAudio = widget.audioLevel;
    final demoAudio = (_lastState == HamsaAgentState.speaking && realAudio < 0.01)
        ? 0.12 + 0.1 * math.sin(nowMs * 0.5) * math.sin(nowMs * 0.31)
        : 0.0;
    final targetAudio = math.max(realAudio, demoAudio);
    
    final audioAlpha = targetAudio > _smoothedAudio ? 0.5 : 0.2;
    _smoothedAudio += (targetAudio - _smoothedAudio) * audioAlpha;

    _animationPhase += clampedDt * 0.95 * (_smoothedAnimSpeed + _smoothedAudio * 2.5);
    _windPhase += clampedDt * (_smoothedWindSpeed + _smoothedAudio * 0.18);

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_program == null) {
      return const SizedBox();
    }

    final stateTime = _stateStartTime != null 
        ? DateTime.now().difference(_stateStartTime!).inMilliseconds / 1000.0 
        : 0.0;

    final colorMain = widget.baseColor;
    // Derive palette similar to colorsToTheme
    final colorLow = Color.lerp(colorMain, Colors.black, 0.4)!;
    final colorMid = Color.lerp(colorMain, colorLow, 0.5)!;
    final colorHigh = Color.lerp(colorMain, Colors.white, 0.3)!;

    return CustomPaint(
      size: const Size.square(256),
      painter: _ShaderOrbPainter(
        shader: _program!.fragmentShader(),
        time: _animationPhase,
        stateTime: stateTime,
        audioLevel: _smoothedAudio,
        agentState: _agentStateToFloat(_lastState),
        warpPower: _smoothedWarpPower + _smoothedAudio * 0.55,
        windPhase: _windPhase,
        breathePulse: _smoothedBreathePulse,
        cMain: colorMain,
        cLow: colorLow,
        cMid: colorMid,
        cHigh: colorHigh,
      ),
    );
  }
}

class _ShaderOrbPainter extends CustomPainter {
  final FragmentShader shader;
  final double time;
  final double stateTime;
  final double audioLevel;
  final double agentState;
  final double warpPower;
  final double windPhase;
  final double breathePulse;
  
  final Color cMain;
  final Color cLow;
  final Color cMid;
  final Color cHigh;

  _ShaderOrbPainter({
    required this.shader,
    required this.time,
    required this.stateTime,
    required this.audioLevel,
    required this.agentState,
    required this.warpPower,
    required this.windPhase,
    required this.breathePulse,
    required this.cMain,
    required this.cLow,
    required this.cMid,
    required this.cHigh,
  });

  @override
  void paint(Canvas canvas, Size size) {
    int i = 0;
    shader.setFloat(i++, size.width);
    shader.setFloat(i++, size.height);
    shader.setFloat(i++, time);
    shader.setFloat(i++, stateTime);
    shader.setFloat(i++, audioLevel);
    shader.setFloat(i++, agentState);
    shader.setFloat(i++, warpPower);
    shader.setFloat(i++, windPhase);
    shader.setFloat(i++, breathePulse);

    shader.setFloat(i++, cMain.r);
    shader.setFloat(i++, cMain.g);
    shader.setFloat(i++, cMain.b);

    shader.setFloat(i++, cLow.r);
    shader.setFloat(i++, cLow.g);
    shader.setFloat(i++, cLow.b);

    shader.setFloat(i++, cMid.r);
    shader.setFloat(i++, cMid.g);
    shader.setFloat(i++, cMid.b);

    shader.setFloat(i++, cHigh.r);
    shader.setFloat(i++, cHigh.g);
    shader.setFloat(i++, cHigh.b);

    final paint = Paint()..shader = shader;
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _ShaderOrbPainter oldDelegate) => true;
}
