enum AiSuggestionStatus {
  pending('pending'),
  applying('applying'),
  applied('applied'),
  rejected('rejected'),
  superseded('superseded'),
  failed('failed');

  const AiSuggestionStatus(this.value);

  final String value;
}
