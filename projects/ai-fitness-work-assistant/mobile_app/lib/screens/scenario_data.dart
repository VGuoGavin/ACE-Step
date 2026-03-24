import 'package:flutter/material.dart';

class ScenarioCardData {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String prompt;
  final String mood;
  final int duration;

  const ScenarioCardData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.prompt,
    required this.mood,
    required this.duration,
  });
}
