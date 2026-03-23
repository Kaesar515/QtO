enum AiChatMessageRole {
  user('user'),
  assistant('assistant');

  final String value;

  const AiChatMessageRole(this.value);

  static AiChatMessageRole fromValue(String value) {
    return AiChatMessageRole.values.firstWhere(
      (item) => item.value == value,
      orElse: () => AiChatMessageRole.assistant,
    );
  }
}
