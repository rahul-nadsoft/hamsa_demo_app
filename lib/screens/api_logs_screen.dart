import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamsa_voice_flutter/hamsa_voice_flutter.dart';

class ApiLogsScreen extends StatelessWidget {
  final List<HamsaApiLog> logs;

  const ApiLogsScreen({super.key, required this.logs});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D0B1F),
        title: const Text(
          'API Logs',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (logs.isNotEmpty)
            TextButton(
              onPressed: () {
                final all = logs.map((l) => l.toString()).join('\n\n');
                Clipboard.setData(ClipboardData(text: all));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Logs copied to clipboard'),
                    backgroundColor: Color(0xFF1E1E2E),
                  ),
                );
              },
              child: const Text('Copy All', style: TextStyle(color: Color(0xFF7B4FFF))),
            ),
        ],
      ),
      body: logs.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long, color: Color(0xFF3D3D5C), size: 48),
                  SizedBox(height: 12),
                  Text(
                    'No logs yet',
                    style: TextStyle(color: Color(0xFF5C5C7A), fontSize: 14),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Connect to an agent to see API calls',
                    style: TextStyle(color: Color(0xFF3D3D5C), fontSize: 12),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: logs.length,
              itemBuilder: (context, index) {
                // Show newest first
                final log = logs[logs.length - 1 - index];
                return _LogCard(log: log);
              },
            ),
    );
  }
}

class _LogCard extends StatefulWidget {
  final HamsaApiLog log;
  const _LogCard({required this.log});

  @override
  State<_LogCard> createState() => _LogCardState();
}

class _LogCardState extends State<_LogCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final statusColor = log.isError
        ? Colors.redAccent
        : log.isSuccess
            ? const Color(0xFF4FFF8F)
            : Colors.orange;

    final endpoint = Uri.parse(log.url).path.split('/').last;

    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withValues(alpha: 0.04),
          border: Border.all(
            color: log.isError
                ? Colors.red.withValues(alpha: 0.3)
                : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  // Method badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: const Color(0xFF7B4FFF).withValues(alpha: 0.2),
                    ),
                    child: Text(
                      log.method,
                      style: const TextStyle(
                        color: Color(0xFFAA88FF),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      endpoint,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  // Status badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: statusColor.withValues(alpha: 0.15),
                    ),
                    child: Text(
                      log.statusCode?.toString() ?? (log.error != null ? 'ERR' : '...'),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    _expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: const Color(0xFF5C5C7A),
                    size: 18,
                  ),
                ],
              ),
            ),
            // Time + duration
            Padding(
              padding: const EdgeInsets.only(left: 14, bottom: 12),
              child: Text(
                '${_formatTime(log.timestamp)}${log.duration != null ? '  •  ${log.duration!.inMilliseconds}ms' : ''}',
                style: const TextStyle(color: Color(0xFF5C5C7A), fontSize: 11),
              ),
            ),
            // Expanded details
            if (_expanded) ...[
              const Divider(color: Color(0xFF1E1E2E), height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (log.requestBody != null) ...[
                      _sectionLabel('REQUEST BODY'),
                      _codeBlock(log.requestBody!),
                      const SizedBox(height: 12),
                    ],
                    if (log.responseBody != null) ...[
                      _sectionLabel('RESPONSE'),
                      _codeBlock(log.responseBody!),
                    ],
                    if (log.error != null) ...[
                      _sectionLabel('ERROR'),
                      _codeBlock(log.error!, isError: true),
                    ],
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: log.toString()));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Copied to clipboard'),
                            backgroundColor: Color(0xFF1E1E2E),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          const Icon(Icons.copy, size: 13, color: Color(0xFF5C5C7A)),
                          const SizedBox(width: 5),
                          const Text(
                            'Copy log',
                            style: TextStyle(color: Color(0xFF5C5C7A), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF5C5C7A),
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _codeBlock(String content, {bool isError = false}) {
    String pretty = content;
    try {
      final decoded = jsonDecode(content);
      pretty = const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {}

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: isError
            ? Colors.red.withValues(alpha: 0.08)
            : const Color(0xFF0A0A14),
        border: Border.all(
          color: isError ? Colors.red.withValues(alpha: 0.2) : const Color(0xFF1E1E2E),
        ),
      ),
      child: Text(
        pretty,
        style: TextStyle(
          color: isError ? Colors.redAccent : const Color(0xFF9999BB),
          fontSize: 11,
          fontFamily: 'monospace',
          height: 1.5,
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}
