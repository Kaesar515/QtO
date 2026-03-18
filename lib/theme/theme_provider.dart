import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

/// Stores the user's theme mode preference.
/// Defaults to dark mode as the master design.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);
