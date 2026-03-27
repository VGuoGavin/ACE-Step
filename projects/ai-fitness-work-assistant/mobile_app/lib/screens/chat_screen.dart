import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/ui_states.dart';

class ChatScreen extends StatefulWidget {
  final AppState state;
  const ChatScreen({super.key, required this.state});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<_ChatBall> _messages = [
    _ChatBall(content: 'Hi Rookie! Want a new focus mix?', isUser: false),
  ];
  final List<String> _quickPrompts = const [
    'Generate running music',
    'Help me focus',
    'Summarize today news',
    'Tell me a joke',
  ];

  void _sendPrompt([String? preset]) async {
    final textFromPreset = preset?.trim();
    final text = _controller.text.trim();
    final prompt = (textFromPreset != null && textFromPreset.isNotEmpty)
        ? textFromPreset
        : text;
    if (prompt.isEmpty) return;

    setState(() {
      _messages.add(_ChatBall(content: prompt, isUser: true));
      _messages.add(
        _ChatBall(
          content: 'Working on "$prompt"...',
          isUser: false,
          isResultCard: true,
        ),
      );
    });
    _controller.clear();

    if (prompt.toLowerCase().contains('music') ||
        prompt.toLowerCase().contains('focus') ||
        prompt.toLowerCase().contains('running')) {
      await widget.state.requestMusic(
        prompt: prompt,
        mode: 'working',
        mood: 'focused',
        durationSeconds: 90,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatBall(
            content: widget.state.musicRequestStatus,
            isUser: false,
            isResultCard: true,
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Chat'),
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? EmptyStateView(
                    title: 'No conversation yet',
                    subtitle:
                        'Start by asking the AI for music or daily support.',
                    actionLabel: 'Generate running music',
                    onAction: () => _sendPrompt('Generate running music'),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (_, index) {
                      final message = _messages[index];
                      return Align(
                        alignment: message.isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: message.isUser
                                ? scheme.primary.withOpacity(0.9)
                                : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                message.content,
                                style: TextStyle(
                                  color: message.isUser
                                      ? scheme.onPrimary
                                      : scheme.onSurface,
                                  fontSize: 14,
                                ),
                              ),
                              if (message.isResultCard && !message.isUser) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: () =>
                                          _sendPrompt('Generate running music'),
                                      child: const Text('Play Music'),
                                    ),
                                    OutlinedButton(
                                      onPressed: () {},
                                      child: const Text('Start Session'),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (widget.state.musicRequestInProgress)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: LoadingStateView(label: 'AI is generating music...'),
            ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemBuilder: (_, i) => ActionChip(
                label: Text(_quickPrompts[i]),
                onPressed: () => _sendPrompt(_quickPrompts[i]),
              ),
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemCount: _quickPrompts.length,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: scheme.surfaceContainer,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    style: TextStyle(color: scheme.onSurface),
                    decoration: const InputDecoration(
                      hintText: 'Ask for a mix, life tip, or workout prompt',
                      border: InputBorder.none,
                    ),
                    onSubmitted: (_) => _sendPrompt(),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.mic_none, color: scheme.onSurfaceVariant),
                  onPressed: () {},
                ),
                IconButton(
                  icon: Icon(Icons.send, color: scheme.onSurfaceVariant),
                  onPressed: _sendPrompt,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatBall {
  final String content;
  final bool isUser;
  final bool isResultCard;
  const _ChatBall({
    required this.content,
    required this.isUser,
    this.isResultCard = false,
  });
}
