import 'dart:io';

void main() async {
  const url =
      'https://huggingface.co/TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF/resolve/main/tinyllama-1.1b-chat-v1.0.Q4_K_M.gguf?download=true';
  const targetPath = 'C:\\NoteAppProject\\assets\\models\\tinyllama.gguf';
  stdout.writeln('Downloading TinyLlama from $url');

  var client = HttpClient();
  client.connectionTimeout = const Duration(minutes: 5);

  try {
    var request = await client.getUrl(Uri.parse(url));
    var response = await request.close();

    // Handle redirects (HuggingFace uses many)
    while (response.statusCode >= 300 &&
        response.statusCode < 400 &&
        response.headers.value('location') != null) {
      final redirect = response.headers.value('location')!;
      stdout.writeln('Redirecting to $redirect');
      request = await client.getUrl(Uri.parse(redirect));
      response = await request.close();
    }

    if (response.statusCode != 200) {
      stdout.writeln('Error: Status code ${response.statusCode}');
      return;
    }

    final file = File(targetPath);
    final IOSink sink = file.openWrite();

    int bytesDownloaded = 0;
    int? contentLength = response.contentLength;

    await response.listen(
      (List<int> chunk) {
        bytesDownloaded += chunk.length;
        sink.add(chunk);
        if (contentLength != -1) {
          double progress = (bytesDownloaded / contentLength) * 100;
          if (bytesDownloaded % (1024 * 1024 * 5) == 0) {
            // Every 5MB
            stdout.writeln(
                'Progress: ${progress.toStringAsFixed(1)}% (${(bytesDownloaded / (1024 * 1024)).toStringAsFixed(1)} MB)');
          }
        }
      },
      onDone: () async {
        await sink.close();
        stdout.writeln(
            'Download complete: ${(bytesDownloaded / (1024 * 1024)).toStringAsFixed(1)} MB saved to $targetPath');
        client.close();
      },
      onError: (e) {
        stdout.writeln('Download error: $e');
        sink.close();
        client.close();
      },
      cancelOnError: true,
    ).asFuture();
  } catch (e) {
    stdout.writeln('Failed to download: $e');
    client.close();
  }
}
