String? normalizeLabelName(String? raw) {
  if (raw == null) return null;

  var value = raw.replaceAll(',', ' ').trim();
  value = value.replaceFirst(RegExp(r'^#+'), '');
  value = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (value.isEmpty) return null;

  final words = value.split(' ');
  final normalized = words.map(_normalizeWord).join(' ').trim();
  return normalized.isEmpty ? null : normalized;
}

List<String> decodeStoredLabels(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return const <String>[];
  }

  final seen = <String>{};
  final labels = <String>[];
  for (final piece in raw.split(',')) {
    final normalized = normalizeLabelName(piece);
    if (normalized == null) continue;
    final key = normalized.toLowerCase();
    if (seen.add(key)) {
      labels.add(normalized);
    }
  }
  labels.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return labels;
}

String? encodeStoredLabels(Iterable<String> labels) {
  final normalized = <String>[];
  final seen = <String>{};

  for (final raw in labels) {
    final label = normalizeLabelName(raw);
    if (label == null) continue;
    final key = label.toLowerCase();
    if (seen.add(key)) {
      normalized.add(label);
    }
  }

  if (normalized.isEmpty) return null;
  normalized.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return normalized.join(', ');
}

bool storedLabelsContain(String? raw, String label) {
  final normalized = normalizeLabelName(label);
  if (normalized == null) return false;
  final target = normalized.toLowerCase();
  return decodeStoredLabels(raw).any((item) => item.toLowerCase() == target);
}

String _normalizeWord(String word) {
  if (word.isEmpty) return word;
  if (word.contains(RegExp(r'[A-Z]')) && word.contains(RegExp(r'[a-z]'))) {
    return word;
  }

  final lowered = word.toLowerCase();
  final first = lowered.substring(0, 1).toUpperCase();
  if (lowered.length == 1) {
    return first;
  }
  return '$first${lowered.substring(1)}';
}
