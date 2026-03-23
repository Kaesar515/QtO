enum AiChatMessageStatus {
  pending('pending'),
  sent('sent'),
  failed('failed');

  final String value;

  const AiChatMessageStatus(this.value);

  static AiChatMessageStatus fromValue(String value) {
    return AiChatMessageStatus.values.firstWhere(
      (item) => item.value == value,
      orElse: () => AiChatMessageStatus.sent,
    );
  }
}
