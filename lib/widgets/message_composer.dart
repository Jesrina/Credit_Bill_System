import 'package:flutter/material.dart';
import '../services/message_service.dart';

/// Bottom sheet with an editable message and buttons to send it through
/// the device's SMS app or WhatsApp (via url_launcher).
class MessageComposer extends StatefulWidget {
  final String phone;
  final String title;
  final String message;

  const MessageComposer({
    super.key,
    required this.phone,
    required this.title,
    required this.message,
  });

  /// Opens the composer as a modal bottom sheet.
  static Future<void> show(
    BuildContext context, {
    required String phone,
    required String title,
    required String message,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => MessageComposer(
        phone: phone,
        title: title,
        message: message,
      ),
    );
  }

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  late final TextEditingController _phoneController;
  late final TextEditingController _messageController;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.phone);
    _messageController = TextEditingController(text: widget.message);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send(MessageChannel channel) async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      _showSnack('Enter a phone number first.', Colors.orange);
      return;
    }
    final message = _messageController.text.trim();
    if (message.isEmpty) {
      _showSnack('Type a message first.', Colors.orange);
      return;
    }

    setState(() => _sending = true);
    final ok = await MessageService.send(
      channel: channel,
      phone: phone,
      message: message,
    );
    if (!mounted) return;
    setState(() => _sending = false);

    if (ok) {
      final app = channel == MessageChannel.sms ? 'SMS' : 'WhatsApp';
      _showSnack('Opening $app for $phone…', Colors.green);
      Navigator.pop(context);
    } else {
      _showSnack(
        channel == MessageChannel.sms
            ? 'Could not open the SMS app.'
            : 'Could not open WhatsApp. Is it installed?',
        Colors.red,
      );
    }
  }

  void _showSnack(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.chat_bubble_outline, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                prefixIcon: Icon(Icons.phone_android),
                hintText: 'e.g. +91 9876543210',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _messageController,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Message',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.message_outlined),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Opens your messaging app with this message pre-filled.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _sending ? null : () => _send(MessageChannel.sms),
                    icon: const Icon(Icons.sms),
                    label: const Text('Send SMS'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _sending
                        ? null
                        : () => _send(MessageChannel.whatsapp),
                    icon: const Icon(Icons.chat),
                    label: const Text('WhatsApp'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
