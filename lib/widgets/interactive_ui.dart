import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamsa_voice_flutter/hamsa_voice_flutter.dart';

// ── Design tokens ────────────────────────────────────────────────────────────

const _kBg = Color(0xFF12121F);
const _kCard = Color(0xFF1C1C2E);
const _kBorder = Color(0xFF2A2A3D);
const _kPurple = Color(0xFF7B4FFF);
const _kBlue = Color(0xFF4F8FFF);
const _kText = Colors.white;
const _kSubtext = Color(0xFF9999BB);
const _kDanger = Color(0xFFFF3B55);

// ── Main overlay widget ──────────────────────────────────────────────────────

/// Drop this as the topmost child in a Stack over the call screen.
/// It listens to [toolCall] and renders the right widget automatically.
class InteractiveOverlay extends StatelessWidget {
  final HamsaToolCall? toolCall;
  final void Function(Map<String, dynamic> result) onResult;

  const InteractiveOverlay({
    super.key,
    required this.toolCall,
    required this.onResult,
  });

  @override
  Widget build(BuildContext context) {
    if (toolCall == null) return const SizedBox.shrink();

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: _OverlayShell(
        key: ValueKey(toolCall!.callId),
        toolCall: toolCall!,
        onResult: onResult,
      ),
    );
  }
}

class _OverlayShell extends StatelessWidget {
  final HamsaToolCall toolCall;
  final void Function(Map<String, dynamic>) onResult;

  const _OverlayShell({super.key, required this.toolCall, required this.onResult});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final n = toolCall.name;
    final a = toolCall.args;
    if (n == 'show_options')  return ShowOptionsWidget(args: a, onResult: onResult);
    if (n == 'confirm_data')  return ConfirmDataWidget(args: a, onResult: onResult);
    if (n == 'show_summary')  return ShowSummaryWidget(args: a, onResult: onResult);
    if (n == 'enter_number')  return EnterNumberWidget(args: a, onResult: onResult);
    if (n == 'enter_text')    return EnterTextWidget(args: a, onResult: onResult);
    if (n == 'pick_date')     return PickDateWidget(args: a, onResult: onResult, context: context);
    if (n == 'ask_yes_no')    return AskYesNoWidget(args: a, onResult: onResult);
    if (n == 'show_info')     return ShowInfoWidget(args: a, onResult: onResult);
    return const SizedBox.shrink();
  }
}

// ── Shared helpers ────────────────────────────────────────────────────────────

Widget _title(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text, style: const TextStyle(color: _kText, fontSize: 17, fontWeight: FontWeight.w700)),
    );

Widget _subtitle(String? text) => text != null && text.isNotEmpty
    ? Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text, style: const TextStyle(color: _kSubtext, fontSize: 13)),
      )
    : const SizedBox.shrink();

Widget _gradientButton({required String label, required VoidCallback onTap, bool danger = false}) {
  return GestureDetector(
    onTap: () { HapticFeedback.mediumImpact(); onTap(); },
    child: Container(
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: danger
            ? null
            : const LinearGradient(colors: [_kPurple, _kBlue]),
        color: danger ? _kDanger : null,
        boxShadow: [BoxShadow(color: (danger ? _kDanger : _kPurple).withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      alignment: Alignment.center,
      child: Text(label, style: const TextStyle(color: _kText, fontWeight: FontWeight.w700, fontSize: 15)),
    ),
  );
}

EdgeInsets get _pad => const EdgeInsets.all(20);

// ── show_options ─────────────────────────────────────────────────────────────

class ShowOptionsWidget extends StatefulWidget {
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) onResult;
  const ShowOptionsWidget({super.key, required this.args, required this.onResult});

  @override State<ShowOptionsWidget> createState() => _ShowOptionsWidgetState();
}

class _ShowOptionsWidgetState extends State<ShowOptionsWidget> {
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.args['initial_selected_id'] as String?;
  }

  @override
  Widget build(BuildContext context) {
    final options = (widget.args['options'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    return Padding(
      padding: _pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(widget.args['title'] as String? ?? ''),
          _subtitle(widget.args['subtitle'] as String?),
          ...options.map((opt) {
            final id = opt['id'] as String;
            final selected = _selectedId == id;
            return GestureDetector(
              onTap: () { HapticFeedback.selectionClick(); setState(() => _selectedId = id); },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: selected ? _kPurple.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.04),
                  border: Border.all(color: selected ? _kPurple : _kBorder, width: selected ? 1.5 : 1),
                ),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(opt['label'] as String? ?? '', style: TextStyle(color: selected ? _kPurple : _kText, fontWeight: FontWeight.w600, fontSize: 14)),
                    if (opt['description'] != null)
                      Text(opt['description'] as String, style: const TextStyle(color: _kSubtext, fontSize: 12)),
                  ])),
                  if (selected) const Icon(Icons.check_circle_rounded, color: _kPurple, size: 20),
                ]),
              ),
            );
          }),
          const SizedBox(height: 8),
          _gradientButton(
            label: 'Confirm',
            onTap: () {
              if (_selectedId == null) return;
              final opt = (widget.args['options'] as List).cast<Map<String,dynamic>>()
                  .firstWhere((o) => o['id'] == _selectedId);
              widget.onResult({'selected_id': _selectedId, 'selected_label': opt['label']});
            },
          ),
        ],
      ),
    );
  }
}

// ── confirm_data ─────────────────────────────────────────────────────────────

class ConfirmDataWidget extends StatefulWidget {
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) onResult;
  const ConfirmDataWidget({super.key, required this.args, required this.onResult});
  @override State<ConfirmDataWidget> createState() => _ConfirmDataWidgetState();
}

class _ConfirmDataWidgetState extends State<ConfirmDataWidget> {
  late List<Map<String, dynamic>> _fields;

  @override
  void initState() {
    super.initState();
    _fields = List<Map<String, dynamic>>.from(
      (widget.args['fields'] as List? ?? []).map((f) => Map<String, dynamic>.from(f as Map)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(widget.args['title'] as String? ?? 'Please confirm your details'),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _kBorder),
            ),
            child: Column(
              children: _fields.asMap().entries.map((e) {
                final f = e.value;
                final isLast = e.key == _fields.length - 1;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    border: isLast ? null : const Border(bottom: BorderSide(color: _kBorder)),
                  ),
                  child: Row(children: [
                    Expanded(child: Text(f['label'] as String? ?? '', style: const TextStyle(color: _kSubtext, fontSize: 14))),
                    Text(f['value'] as String? ?? '', style: const TextStyle(color: _kText, fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onResult({'confirmed': false, 'rejected_field': f['label'], 'fields': _fields});
                      },
                      child: const Icon(Icons.edit_outlined, color: _kSubtext, size: 18),
                    ),
                  ]),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: () {
              HapticFeedback.mediumImpact();
              widget.onResult({'confirmed': true, 'fields': _fields});
            },
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFB0C4DE),
                borderRadius: BorderRadius.circular(26),
              ),
              alignment: Alignment.center,
              child: const Text('Looks good', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600, fontSize: 15)),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              widget.onResult({'confirmed': false, 'fields': _fields});
            },
            child: Container(
              height: 44,
              alignment: Alignment.center,
              child: const Text("No, that's wrong", style: TextStyle(color: _kSubtext, fontSize: 14)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── show_summary ─────────────────────────────────────────────────────────────

class ShowSummaryWidget extends StatelessWidget {
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) onResult;
  const ShowSummaryWidget({super.key, required this.args, required this.onResult});

  @override
  Widget build(BuildContext context) {
    final fields = (args['fields'] as List? ?? []).cast<Map<String, dynamic>>();
    return Padding(
      padding: _pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(args['title'] as String? ?? "Your details have been submitted"),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _kBorder),
            ),
            child: Column(
              children: fields.asMap().entries.map((e) {
                final f = e.value;
                final isLast = e.key == fields.length - 1;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    border: isLast ? null : const Border(bottom: BorderSide(color: _kBorder)),
                  ),
                  child: Row(children: [
                    Expanded(child: Text(f['label'] as String? ?? '', style: const TextStyle(color: _kSubtext, fontSize: 14))),
                    Text(f['value'] as String? ?? '', style: const TextStyle(color: _kText, fontSize: 14, fontWeight: FontWeight.w600)),
                  ]),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: () {
              HapticFeedback.mediumImpact();
              onResult({'dismissed': true});
            },
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFB0C4DE),
                borderRadius: BorderRadius.circular(26),
              ),
              alignment: Alignment.center,
              child: const Text('Got it', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── enter_number ─────────────────────────────────────────────────────────────

class EnterNumberWidget extends StatefulWidget {
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) onResult;
  const EnterNumberWidget({super.key, required this.args, required this.onResult});
  @override State<EnterNumberWidget> createState() => _EnterNumberWidgetState();
}

class _EnterNumberWidgetState extends State<EnterNumberWidget> {
  String _value = '';
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _value = widget.args['initial_value'] as String? ?? '';
  }

  int get _maxLength => (widget.args['max_length'] as int?) ?? 12;

  void _tap(String digit) {
    if (_value.length >= _maxLength) return;
    HapticFeedback.selectionClick();
    setState(() => _value += digit);
  }

  void _delete() {
    if (_value.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _value = _value.substring(0, _value.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(widget.args['title'] as String? ?? ''),
          _subtitle(widget.args['subtitle'] as String?),
          // Display
          Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kBorder),
            ),
            child: Text(
              _value.isEmpty ? '—' : _value,
              style: TextStyle(color: _value.isEmpty ? _kSubtext : _kText, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: 4),
            ),
          ),
          const SizedBox(height: 16),
          // Keypad
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.2,
            children: [
              ...['1','2','3','4','5','6','7','8','9','*','0','#'].map((k) =>
                _KeypadButton(label: k, onTap: () => _tap(k)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: _delete,
              child: Container(
                height: 48,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: _kBorder)),
                alignment: Alignment.center,
                child: const Icon(Icons.backspace_outlined, color: _kSubtext, size: 20),
              ),
            )),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: GestureDetector(
              onTap: () {
                HapticFeedback.mediumImpact();
                if (_value.isNotEmpty && !_submitted) {
                  _submitted = true;
                  widget.onResult({'value': _value});
                }
              },
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF4A4F58),
                  borderRadius: BorderRadius.circular(24),
                ),
                alignment: Alignment.center,
                child: const Text('Confirm', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
              ),
            )),
          ]),
        ],
      ),
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _KeypadButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: _kBorder)),
      alignment: Alignment.center,
      child: Text(label, style: const TextStyle(color: _kText, fontSize: 18, fontWeight: FontWeight.w600)),
    ),
  );
}

// ── enter_text ───────────────────────────────────────────────────────────────

class EnterTextWidget extends StatefulWidget {
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) onResult;
  const EnterTextWidget({super.key, required this.args, required this.onResult});
  @override State<EnterTextWidget> createState() => _EnterTextWidgetState();
}

class _EnterTextWidgetState extends State<EnterTextWidget> {
  late TextEditingController _ctrl;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.args['initial_value'] as String? ?? '');
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  TextInputType get _keyboardType {
    switch (widget.args['input_type'] as String?) {
      case 'email': return TextInputType.emailAddress;
      case 'tel':   return TextInputType.phone;
      default:      return TextInputType.text;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(widget.args['title'] as String? ?? 'Enter text'),
          if (widget.args['subtitle'] != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(widget.args['subtitle'] as String, style: const TextStyle(color: _kSubtext, fontSize: 13)),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            style: const TextStyle(color: _kText),
            keyboardType: _keyboardType,
            textInputAction: TextInputAction.done,
            onSubmitted: (v) {
              if (v.isNotEmpty && !_submitted) {
                _submitted = true;
                widget.onResult({'value': v});
              }
            },
            decoration: InputDecoration(
              filled: true,
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kPurple, width: 1.5)),
            ),
          ),
          const SizedBox(height: 12),
          _gradientButton(label: 'Confirm', onTap: () {
            if (_ctrl.text.trim().isNotEmpty && !_submitted) {
              _submitted = true;
              widget.onResult({'value': _ctrl.text.trim()});
            }
          }),
        ],
      ),
    );
  }
}

// ── pick_date ─────────────────────────────────────────────────────────────────

class PickDateWidget extends StatefulWidget {
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) onResult;
  final BuildContext context;
  const PickDateWidget({super.key, required this.args, required this.onResult, required this.context});
  @override State<PickDateWidget> createState() => _PickDateWidgetState();
}

class _PickDateWidgetState extends State<PickDateWidget> {
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    final iv = widget.args['initial_value'] as String?;
    if (iv != null) _selected = DateTime.tryParse(iv);
  }

  DateTime? _parseDate(String? s) => s != null ? DateTime.tryParse(s) : null;

  String _fmt(DateTime d) => '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';

  Future<void> _pick() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: widget.context,
      initialDate: _selected ?? now,
      firstDate: _parseDate(widget.args['min_date'] as String?) ?? DateTime(1900),
      lastDate: _parseDate(widget.args['max_date'] as String?) ?? DateTime(2100),
      builder: (ctx, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(primary: _kPurple, surface: _kCard),
          dialogBackgroundColor: _kCard,
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _selected = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(widget.args['title'] as String? ?? ''),
          _subtitle(widget.args['subtitle'] as String?),
          GestureDetector(
            onTap: _pick,
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _selected != null ? _kPurple : _kBorder),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.calendar_today_rounded, color: _kPurple, size: 18),
                const SizedBox(width: 10),
                Text(
                  _selected != null ? _fmt(_selected!) : 'Tap to pick a date',
                  style: TextStyle(color: _selected != null ? _kText : _kSubtext, fontSize: 16, fontWeight: FontWeight.w500),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          _gradientButton(label: 'Confirm', onTap: () {
            if (_selected != null) widget.onResult({'value': _fmt(_selected!)});
          }),
        ],
      ),
    );
  }
}

// ── ask_yes_no ────────────────────────────────────────────────────────────────

class AskYesNoWidget extends StatelessWidget {
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) onResult;
  const AskYesNoWidget({super.key, required this.args, required this.onResult});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(args['question'] as String? ?? ''),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: () { HapticFeedback.mediumImpact(); onResult({'answer': 'no'}); },
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _kBorder),
                ),
                alignment: Alignment.center,
                child: Text(args['no_label'] as String? ?? 'No',
                  style: const TextStyle(color: _kText, fontWeight: FontWeight.w600, fontSize: 15)),
              ),
            )),
            const SizedBox(width: 10),
            Expanded(child: _gradientButton(
              label: args['yes_label'] as String? ?? 'Yes',
              onTap: () => onResult({'answer': 'yes'}),
            )),
          ]),
        ],
      ),
    );
  }
}

// ── show_info ─────────────────────────────────────────────────────────────────

class ShowInfoWidget extends StatelessWidget {
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) onResult;
  const ShowInfoWidget({super.key, required this.args, required this.onResult});

  @override
  Widget build(BuildContext context) {
    final items = (args['items'] as List? ?? []).cast<Map<String, dynamic>>();
    return Padding(
      padding: _pad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [_kPurple, _kBlue]), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.info_outline_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(args['title'] as String? ?? '', style: const TextStyle(color: _kText, fontSize: 16, fontWeight: FontWeight.w700))),
            GestureDetector(
              onTap: () => onResult({'dismissed': true}),
              child: const Icon(Icons.close_rounded, color: _kSubtext, size: 20),
            ),
          ]),
          if (args['content'] != null) ...[
            const SizedBox(height: 10),
            Text(args['content'] as String, style: const TextStyle(color: _kSubtext, fontSize: 13, height: 1.5)),
          ],
          if (items.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Expanded(child: Text(item['label'] as String? ?? '', style: const TextStyle(color: _kSubtext, fontSize: 13))),
                Text(item['value'] as String? ?? '', style: const TextStyle(color: _kText, fontSize: 13, fontWeight: FontWeight.w600)),
              ]),
            )),
          ],
        ],
      ),
    );
  }
}
