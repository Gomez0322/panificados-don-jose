import 'package:flutter/material.dart';

import '../../app/di/service_locator.dart';
import '../services/support_chatbot_gateway.dart';
import '../services/support_chatbot_service.dart';

class SupportChatPage extends StatefulWidget {
  const SupportChatPage({super.key, this.gateway});

  final SupportChatbotGateway? gateway;

  @override
  State<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends State<SupportChatPage> {
  static const _accentColor = Color(0xFFB9573F);
  static const _textColor = Color(0xFF30251F);
  static const _mutedColor = Color(0xFF87766A);

  late final SupportChatbotService _chatbot;
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isSending = false;

  bool get _hasDraft => _messageController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    final gateway =
        widget.gateway ??
        (getIt.isRegistered<SupportChatbotGateway>()
            ? getIt<SupportChatbotGateway>()
            : null);
    _chatbot = SupportChatbotService(gateway: gateway);
    _messages.add(
      _ChatMessage(text: _chatbot.responder('Hola'), isUser: false),
    );
    _messageController.addListener(_onDraftChanged);
  }

  @override
  void dispose() {
    _messageController
      ..removeListener(_onDraftChanged)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    setState(() {});
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _isSending) return;

    final previousMessages = _messages
        .where((entry) => !entry.isTyping)
        .toList();
    final historyStart = previousMessages.length > 10
        ? previousMessages.length - 10
        : 0;
    final history = previousMessages
        .skip(historyStart)
        .map(
          (entry) => SupportChatbotHistoryEntry(
            role: entry.isUser ? 'user' : 'model',
            text: entry.text,
          ),
        )
        .toList();
    _messageController.clear();
    setState(() {
      _isSending = true;
      _messages
        ..add(_ChatMessage(text: message, isUser: true))
        ..add(
          const _ChatMessage(
            text: 'Escribiendo...',
            isUser: false,
            isTyping: true,
          ),
        );
    });
    _scrollToBottom();

    final response = await _chatbot.responderConHistorial(
      mensaje: message,
      historial: history,
    );
    if (!mounted) return;
    setState(() {
      _isSending = false;
      _messages
        ..removeWhere((entry) => entry.isTyping)
        ..add(_ChatMessage(text: response, isUser: false));
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _accentColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.support_agent,
                color: Colors.white,
                size: 25,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Asistente virtual',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Ayuda automática',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: _mutedColor, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE9E0D7)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Expanded(child: _buildMessages()),
                    _buildComposer(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessages() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];
        return Padding(
          padding: EdgeInsets.only(
            bottom: index == _messages.length - 1 ? 0 : 16,
          ),
          child: _MessageBubble(message: message),
        );
      },
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE9E0D7))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
              decoration: InputDecoration(
                hintText: 'Escribí tu pregunta...',
                filled: true,
                fillColor: const Color(0xFFF9F5EF),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            onPressed: _hasDraft && !_isSending ? _sendMessage : null,
            tooltip: 'Enviar mensaje',
            style: IconButton.styleFrom(
              backgroundColor: _accentColor,
              disabledBackgroundColor: const Color(0xFFD8CEC6),
              foregroundColor: Colors.white,
              fixedSize: const Size(50, 50),
            ),
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  static const _accentColor = Color(0xFFB9573F);
  static const _textColor = Color(0xFF30251F);

  final _ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          mainAxisAlignment: isUser
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser) ...[_avatar(isUser: false), const SizedBox(width: 8)],
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.78,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: isUser ? _accentColor : const Color(0xFFF9F5EF),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(isUser ? 18 : 5),
                      bottomRight: Radius.circular(isUser ? 5 : 18),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    child: message.isTyping
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 9),
                              Text(
                                message.text,
                                style: const TextStyle(
                                  color: _textColor,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            message.text,
                            style: TextStyle(
                              color: isUser ? Colors.white : _textColor,
                              fontSize: 14,
                              height: 1.4,
                            ),
                          ),
                  ),
                ),
              ),
            ),
            if (isUser) ...[const SizedBox(width: 8), _avatar(isUser: true)],
          ],
        );
      },
    );
  }

  Widget _avatar({required bool isUser}) {
    return CircleAvatar(
      radius: 16,
      backgroundColor: isUser ? const Color(0xFFE7D9CB) : _accentColor,
      child: Icon(
        isUser ? Icons.person_outline : Icons.auto_awesome,
        size: 18,
        color: isUser ? _textColor : Colors.white,
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.text,
    required this.isUser,
    this.isTyping = false,
  });

  final String text;
  final bool isUser;
  final bool isTyping;
}
