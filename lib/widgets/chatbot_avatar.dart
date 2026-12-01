import 'package:flutter/material.dart';

/// Imagen del asistente (chatbot) de MedControl, usada por enfermería y
/// biomédica. Fondo transparente: se ve bien sobre fondos claros y oscuros.
class ChatbotAvatar extends StatelessWidget {
  final double size;
  const ChatbotAvatar({super.key, this.size = 32});

  static const asset = 'assets/images/chatbot.png';

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Asistente MedControl',
      );
}
