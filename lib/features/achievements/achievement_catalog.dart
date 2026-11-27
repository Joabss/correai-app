import 'package:flutter/material.dart';

/// Visual metadata (color) for each achievement badge, mirrored from the original badge pack.
/// Paired with [Achievement] (name/description/unlocked state) coming from the backend catalog.
const Map<String, Color> badgeColors = {
  'primeiro_passo': Color(0xFF059669),
  'corrida_5k': Color(0xFFB4652A),
  'corrida_10k': Color(0xFF8B95A1),
  'meia_maratona': Color(0xFFD97706),
  'maratona': Color(0xFF7C3AED),
  'madrugador': Color(0xFFEA580C),
  'coruja': Color(0xFF3730A3),
  'sequencia_7': Color(0xFFDC2626),
  'sequencia_30': Color(0xFFDB2777),
  'rei_da_montanha': Color(0xFF0D9488),
  'relampago': Color(0xFF0891B2),
  'chuva': Color(0xFF2563EB),
  'sol_a_pino': Color(0xFFF59E0B),
  'centuriao': Color(0xFFCA8A04),
  'em_grupo': Color(0xFF65A30D),
  'explorador': Color(0xFF475569),
  'coracao_forte': Color(0xFFE11D48),
  'recorde_pessoal': Color(0xFFC026D3),
  'campeao': Color(0xFFB45309),
};

Color badgeColor(String code) => badgeColors[code] ?? Colors.grey;

String badgeAsset(String code) => 'assets/badges/$code.svg';
