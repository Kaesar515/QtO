enum AiJobStatus {
  queued('queued'),
  processing('processing'),
  succeeded('succeeded'),
  failed('failed'),
  discarded('discarded');

  const AiJobStatus(this.value);

  final String value;
}
