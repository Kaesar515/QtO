enum AiSuggestionStatus {
  pending('pending'),
  applied('applied'),
  rejected('rejected'),
  superseded('superseded'),
  failed('failed');

  const AiSuggestionStatus(this.value);

  final String value;
}
