import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';

import '../models/waiting_room.dart';
import '../models/client.dart';
import '../models/message.dart';
import '../services/supabase_service.dart';
import '../services/sqlite_service.dart';
import '../providers/client_provider.dart';
import 'medical_form_simple_page.dart';

class WaitingRoomChatPage extends StatefulWidget {
  final WaitingRoom waitingRoom;
  final Client currentClient;

  const WaitingRoomChatPage(
      {super.key, required this.waitingRoom, required this.currentClient});

  @override
  State<WaitingRoomChatPage> createState() => _WaitingRoomChatPageState();
}

class _WaitingRoomChatPageState extends State<WaitingRoomChatPage> {
  final SupabaseService _supabase = SupabaseService();
  final SQLiteService _sqlite = SQLiteService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late StreamSubscription<Message> _streamSub;
  List<Message> _messages = [];

  @override
  void initState() {
    super.initState();
    _loadLocalMessages();
    _streamSub = _supabase
        .streamMessagesForWaitingRoom(widget.waitingRoom.id)
        .listen((message) async {
      // Save locally and update UI
      try {
        await _sqlite.insertMessage(message);
      } catch (_) {}

      setState(() {
        _messages.add(message);
      });
      _scrollToEnd();
    });
  }

  Future<void> _loadLocalMessages() async {
    final msgs = await _sqlite.getMessagesByWaitingRoom(widget.waitingRoom.id);
    setState(() {
      _messages = msgs;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  void _scrollToEnd() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _streamSub.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final id = const Uuid().v4();
    final now = DateTime.now().toUtc();

    final message = Message(
      id: id,
      createdAt: now,
      waitingRoomId: widget.waitingRoom.id,
      clientId: widget.currentClient.id,
      messageText: text,
      isRead: false,
    );

    setState(() {
      _messages.add(message);
    });

    _controller.clear();
    _scrollToEnd();

    // Save locally
    try {
      await _sqlite.insertMessage(message);
    } catch (e) {
      // ignore
    }

    // Send to Supabase (best-effort)
    try {
      await _supabase.insertMessage(message);
    } catch (e) {
      // TODO: queue for later sync
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message not sent (queued offline)')));
    }
  }

  String _formatTimestamp(DateTime dt) {
    try {
      final local = dt.toLocal();
      return DateFormat('HH:mm dd/MM').format(local);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientProvider = context.watch<ClientProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.waitingRoom.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.description),
            tooltip: 'Medical Form',
            onPressed: () async {
              // Navigate to medical form page for this client
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) =>
                    MedicalFormSimplePage(client: widget.currentClient),
              ));
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final senderName = clientProvider.clients
                    .firstWhere(
                      (c) => c.id == msg.clientId,
                      orElse: () => Client(
                          id: msg.clientId,
                          name: msg.clientId.substring(0, 6),
                          createdAt: DateTime.now(),
                          lng: 0,
                          lat: 0,
                          waitingRoomId: widget.waitingRoom.id),
                    )
                    .name;

                final isMe = msg.clientId == widget.currentClient.id;

                return Align(
                  alignment:
                      isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Card(
                      color: isMe ? Colors.blue.shade50 : Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 8.0, horizontal: 12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              senderName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            Text(msg.messageText),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.bottomRight,
                              child: Text(_formatTimestamp(msg.createdAt),
                                  style: const TextStyle(
                                      fontSize: 10, color: Colors.grey)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Écrire un message...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _sendMessage,
                    child: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
