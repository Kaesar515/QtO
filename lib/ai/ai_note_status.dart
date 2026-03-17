class AiNoteStatus {
  static const queued = 'queued';
  static const processing = 'processing';
  static const succeeded = 'succeeded';
  static const failed = 'failed';

  static const values = <String>{
    queued,
    processing,
    succeeded,
    failed,
  };

  static bool isValid(String value) => values.contains(value);
}
