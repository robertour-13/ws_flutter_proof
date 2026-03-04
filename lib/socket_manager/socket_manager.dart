//import 'dart:io'; // ✅ Importante para usar Socket
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart'; // ✅ Necesario para IOWebSocketChannel


void main() {
  runApp(const MaterialApp(home: WsConsole()));
}


class WsConsole extends StatefulWidget {
  const WsConsole({super.key});

  @override
  State<WsConsole> createState() => _WsConsoleState();
}

class _WsConsoleState extends State<WsConsole> {
  final urlCtrl = TextEditingController(text: "192.168.1.1");
  final msgCtrl = TextEditingController(text: '00000000001900000000000000');

  WebSocketChannel? channel;
  bool connected = false;
  final List<String> log = [];


  @override
  void dispose() {
    urlCtrl.dispose();
    msgCtrl.dispose();
    _disconnect();
    super.dispose();
  }

  void _addLog(String s) {
    if (!mounted) return;
    setState(() => log.add('${DateTime.now().hour}:${DateTime.now().minute}:${DateTime.now().second} -> $s'));
  }

  Future<void> _connect() async {
    if (connected) return;

    try {
      // 1. Limpieza y construcción de la URI
      String urlInput = urlCtrl.text.trim();
      if (!urlInput.startsWith('ws://')) urlInput = 'ws://$urlInput';
      //if (!urlInput.endsWith('/')) urlInput = '$urlInput/';
      
      final uri = Uri.parse(urlInput);
      _addLog('Conectando a: $uri');

      // 2. Uso de IOWebSocketChannel para habilitar Headers
      channel = IOWebSocketChannel.connect(
        uri,
        headers: {
          'Connection': 'Upgrade',
          'Upgrade': 'websocket',
          'Origin': 'http://192.168.1.1', 
          'User-Agent': 'Mozilla/5.0',
        },
        pingInterval: const Duration(seconds: 5),
      );

      // 3. Escuchar el stream
      channel!.stream.listen(
        (event) {
          setState(() => connected = true);
          if (event is String) {
            _addLog('RX (txt): $event');
          } else {
            final bytes = Uint8List.fromList(event);
            _addLog('RX (bin): ${_toHex(bytes)}');
          }
        },
        onError: (e) {
          _addLog('ERROR: $e');
          _disconnect();
        },
        onDone: () {
          _addLog('Servidor cerró conexión');
          _disconnect();
        },
      );

      // Marcamos como conectado inicialmente para permitir el envío
      setState(() => connected = true);
      _addLog('Handshake enviado...');

    } catch (e) {
      _addLog('FAIL: $e');
      _disconnect();
    }
  }

  void _disconnect() {
    channel?.sink.close();
    channel = null;
    setState(() => connected = false);
  }

  void _sendText() {
    if (!connected || channel == null) return;
    final text = msgCtrl.text;
    channel!.sink.add(text);
    _addLog('TX (txt): $text');
  }

  void _sendHex() {
    if (!connected || channel == null) return;
    try {
      final bytes = _parseHex(msgCtrl.text.trim());
      channel!.sink.add(bytes);
      _addLog('TX (bin): ${_toHex(bytes)}');
    } catch (e) {
      _addLog('Error HEX: $e');
    }
  }

  Uint8List _parseHex(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (cleaned.length.isOdd) throw const FormatException('Impar');
    final out = Uint8List(cleaned.length ~/ 2);
    for (int i = 0; i < out.length; i++) {
      out[i] = int.parse(cleaned.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  String _toHex(Uint8List b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(' ');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        title: const Text('WebSocket Console'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'URL (ej: 192.168.1.1)')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: ElevatedButton(onPressed: connected ? null : _connect, child: const Text('Connect'))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton(onPressed: connected ? _disconnect : null, child: const Text('Disconnect'))),
              ],
            ),
            const SizedBox(height: 20),
            TextField(controller: msgCtrl, decoration: const InputDecoration(labelText: 'Mensaje (Texto o Hex)')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: ElevatedButton(onPressed: _sendText, child: const Text('Send Text'))),
                const SizedBox(width: 10),
                Expanded(child: ElevatedButton(onPressed: _sendHex, child: const Text('Send Hex'))),
              ],
            ),
            const Divider(),
            Expanded(
              child: ListView.builder(
                itemCount: log.length,
                itemBuilder: (context, i) => Text(log[i], style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}