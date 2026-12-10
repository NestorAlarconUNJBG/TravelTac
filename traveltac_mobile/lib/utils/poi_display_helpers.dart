part of '../main.dart';

const _eyebrowStyle = TextStyle(
  color: _clay,
  fontSize: 11,
  fontWeight: FontWeight.w800,
  letterSpacing: 1.3,
);

IconData _categoryIcon(String category) => switch (category) {
  'Arqueología' => Icons.account_balance_rounded,
  'Historia' => Icons.history_edu_rounded,
  'Naturaleza' => Icons.landscape_rounded,
  'Arquitectura' => Icons.church_rounded,
  _ => Icons.place_rounded,
};

String _formatDistance(double distanceKm) => distanceKm < 1
    ? '${(distanceKm * 1000).round()} m de ti'
    : '${distanceKm.toStringAsFixed(1)} km de ti';
