class AiNoteStatus {
  static const queued = 'queued';
  static const processing = 'processing';
  static const retrying = 'retrying';
  static const succeeded = 'succeeded';
  static const failed = 'failed';
  static const dismissed = 'dismissed';

  static const values = <String>{
    queued,
    processing,
    retrying,
    succeeded,
    failed,
    dismissed,
  };

  static bool isValid(String value) => values.contains(value);
}
