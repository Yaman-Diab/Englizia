/// A recording of the learner's voice, kept in a file on the phone for this
/// try only: played by «قارن», or sent once to the server's speech to text.
final class Recording {
  const Recording(this.file, this.length);

  final Uri file;
  final Duration length;
}

/// The microphone to a file, for the cloud's speech to text (S §9, FR-A18-01)
/// and «قارن» (FR-A11-02). Screens never use it; `CloudSpeechListener` does.
abstract interface class VoiceRecorder {
  /// Starts recording; false when the phone can't. [onLevel] gets the
  /// microphone's level, 0 to 1.
  Future<bool> start({required void Function(double level) onLevel});

  /// Stops, and gives what was recorded; null when nothing was.
  Future<Recording?> stop();

  /// Deletes a recording's file.
  Future<void> delete(Recording recording);
}

/// No recorder in the app yet (STATUS D-188): the phone's engine hears
/// everything, and nothing is recorded.
final class NoVoiceRecorder implements VoiceRecorder {
  const NoVoiceRecorder();

  @override
  Future<bool> start({required void Function(double level) onLevel}) async =>
      false;

  @override
  Future<Recording?> stop() async => null;

  @override
  Future<void> delete(Recording recording) async {}
}
