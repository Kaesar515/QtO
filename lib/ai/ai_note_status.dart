class AiNoteStatus {
  static const queued = 'queued';
  static const processing = 'processing';
  static const retrying = 'retrying';
  static const succeeded = 'succeeded';
  static const failed = 'failed';

  static const values = <String>{
    queued,
    processing,
    retrying,
    succeeded,
    failed,
  };

  static bool isValid(String value) => values.contains(value);
}
