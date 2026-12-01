import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../services/chatbot_biomedico.dart';
import '../../widgets/chatbot_avatar.dart';

// ═══════════════════════════════════════════════════════════════════════
//  CHATBOT BIOMÉDICO — Identificación de equipos y guías de mantenimiento
// ═══════════════════════════════════════════════════════════════════════
class ChatbotBiomedicoScreen extends StatefulWidget {
  const ChatbotBiomedicoScreen({super.key});

  @override
  State<ChatbotBiomedicoScreen> createState() =>
      _ChatbotBiomedicoScreenState();
}

class _ChatbotBiomedicoScreenState extends State<ChatbotBiomedicoScreen> {
  final _ctrl        = TextEditingController();
  final _scroll      = ScrollController();
  final List<_Msg>   _msgs = [];
  bool _escribiendo  = false;

  @override
  void initState() {
    super.initState();
    _addBot('¡Hola! Soy el asistente biomédico de MedControl 🤖\n\n'
        'Puedo ayudarte con:\n'
        '• Identificar tipos de equipos médicos\n'
        '• Guías de mantenimiento preventivo\n'
        '• Diagnóstico de problemas comunes\n\n'
        'Escribe el nombre o modelo de un equipo (ej: "ABL90", "BC-6200", "ventilador").\n'
        'Para una solución directa usa ⚡ Arreglo rápido.');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _addBot(String text) {
    setState(() => _msgs.add(_Msg(text: text, esUsuario: false)));
    _scrollBottom();
  }

  void _scrollBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _enviar() async {
    final texto = _ctrl.text.trim();
    if (texto.isEmpty) return;

    setState(() {
      _msgs.add(_Msg(text: texto, esUsuario: true));
      _ctrl.clear();
      _escribiendo = true;
    });
    _scrollBottom();

    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    final respuesta = ChatbotBiomedico.responder(texto);
    setState(() {
      _escribiendo = false;
      _msgs.add(_Msg(text: respuesta, esUsuario: false));
    });
    _scrollBottom();
  }

  // ── Sugerencias rápidas ─────────────────────────────────────────────
  static const _sugerencias = ChatbotBiomedico.sugerencias;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF0F4FF),
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          title: Row(
            children: [
              const ChatbotAvatar(size: 38),
              const SizedBox(width: 10),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Asistente Biomédico',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold)),
                  Text('Base de conocimiento de equipos',
                      style: TextStyle(
                          fontSize: 11, color: Colors.white70)),
                ],
              ),
            ],
          ),
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_outlined),
              onPressed: () {
                setState(() => _msgs.clear());
                _addBot('Chat reiniciado. ¿Sobre qué equipo médico necesitas información?');
              },
            ),
          ],
        ),
        body: Column(
          children: [
            // Sugerencias
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _sugerencias.map((s) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(s, style: const TextStyle(fontSize: 12)),
                      avatar: const Icon(Icons.medical_services_outlined,
                          size: 14, color: AppColors.primary),
                      onPressed: () {
                        _ctrl.text = s;
                        _enviar();
                      },
                      backgroundColor: AppColors.surfaceVariant,
                      side: const BorderSide(color: AppColors.divider),
                    ),
                  )).toList(),
                ),
              ),
            ),

            // Mensajes
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                itemCount: _msgs.length + (_escribiendo ? 1 : 0),
                itemBuilder: (_, i) {
                  if (_escribiendo && i == _msgs.length) {
                    return const _TypingBubble();
                  }
                  return _BurbujaMensaje(msg: _msgs[i]);
                },
              ),
            ),

            // Input
            Container(
              color: Colors.white,
              padding: EdgeInsets.fromLTRB(
                  12, 10, 12,
                  MediaQuery.of(context).padding.bottom + 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      onSubmitted: (_) => _enviar(),
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        hintText: 'Pregunta sobre un equipo médico...',
                        hintStyle: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 14),
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _enviar,
                    child: Container(
                      width: 46, height: 46,
                      decoration: const BoxDecoration(
                          color: AppColors.primary, shape: BoxShape.circle),
                      child: const Icon(Icons.send_rounded,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

// ── Burbuja de mensaje ─────────────────────────────────────────────────
class _BurbujaMensaje extends StatelessWidget {
  final _Msg msg;
  const _BurbujaMensaje({required this.msg});

  @override
  Widget build(BuildContext context) {
    final esUsuario = msg.esUsuario;
    final burbuja = Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.82),
        decoration: BoxDecoration(
          color: esUsuario ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft:     const Radius.circular(18),
            topRight:    const Radius.circular(18),
            bottomLeft:  Radius.circular(esUsuario ? 18 : 4),
            bottomRight: Radius.circular(esUsuario ? 4  : 18),
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.07),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ],
        ),
        child: Text(
          msg.text,
          style: TextStyle(
            color:    esUsuario ? Colors.white : AppColors.textPrimary,
            fontSize: 13.5,
            height:   1.45,
          ),
        ),
      );
    if (esUsuario) {
      return Align(alignment: Alignment.centerRight, child: burbuja);
    }
    // Las respuestas del asistente llevan su imagen al lado.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Padding(
          padding: EdgeInsets.only(right: 6, bottom: 10),
          child: ChatbotAvatar(size: 28),
        ),
        Flexible(child: burbuja),
      ],
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.07),
                  blurRadius: 4,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) => _Dot(delay: i * 200)),
          ),
        ),
      );
}

class _Dot extends StatefulWidget {
  final int delay;
  const _Dot({required this.delay});
  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600))
      ..repeat(reverse: true);
    _anim = Tween(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
    Future.delayed(Duration(milliseconds: widget.delay),
        () { if (mounted) _ctrl.forward(); });
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: FadeTransition(
      opacity: _anim,
      child: Container(
        width: 7, height: 7,
        decoration: const BoxDecoration(
            color: AppColors.textSecondary, shape: BoxShape.circle),
      ),
    ),
  );
}

class _Msg {
  final String text;
  final bool esUsuario;
  _Msg({required this.text, required this.esUsuario});
}
