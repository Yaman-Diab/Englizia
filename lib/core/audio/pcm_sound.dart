import 'dart:math' as math;
import 'dart:typed_data';

/// The microphone's sound as the live words use it: 16-bit little-endian
/// mono samples at [PcmSound.rate].
abstract final class PcmSound {
  static const rate = 16000;
  static const bytesPerSecond = rate * 2;

  static int _samples(Uint8List pcm) => pcm.length ~/ 2;

  static ByteData _view(Uint8List pcm) => ByteData.sublistView(pcm);

  /// G.711 μ-law, one byte a sample: half the data, for a slow line.
  static Uint8List muLaw(Uint8List pcm) {
    final view = _view(pcm);
    final out = Uint8List(_samples(pcm));
    for (var i = 0; i < out.length; i++) {
      out[i] = _muLawOf(view.getInt16(i * 2, Endian.little));
    }
    return out;
  }

  static int _muLawOf(int sample) {
    const bias = 0x84;
    const clip = 32635;
    final sign = sample < 0 ? 0x80 : 0;
    final loud = math.min(sample.abs(), clip) + bias;
    var exponent = 7;
    for (var mask = 0x4000; loud & mask == 0 && exponent > 0; mask >>= 1) {
      exponent--;
    }
    final mantissa = (loud >> (exponent + 3)) & 0x0F;
    return ~(sign | (exponent << 4) | mantissa) & 0xFF;
  }

  /// The loudest moment, in dBFS: 0 at the most, -160 in silence.
  static double peak(Uint8List pcm) {
    final view = _view(pcm);
    var most = 0;
    for (var i = 0; i < _samples(pcm); i++) {
      most = math.max(most, view.getInt16(i * 2, Endian.little).abs());
    }
    return most == 0 ? -160 : 20 * math.log(most / 32768) / math.ln10;
  }

  static Duration lengthOf(Uint8List pcm) =>
      Duration(milliseconds: pcm.length * 1000 ~/ bytesPerSecond);

  /// [pcm] as a WAV file's bytes.
  static Uint8List wav(Uint8List pcm) {
    final head = ByteData(44);
    void name(int at, String text) {
      for (var i = 0; i < text.length; i++) {
        head.setUint8(at + i, text.codeUnitAt(i));
      }
    }

    name(0, 'RIFF');
    head.setUint32(4, 36 + pcm.length, Endian.little);
    name(8, 'WAVEfmt ');
    head
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)
      ..setUint32(24, rate, Endian.little)
      ..setUint32(28, bytesPerSecond, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little);
    name(36, 'data');
    head.setUint32(40, pcm.length, Endian.little);
    return (BytesBuilder(copy: false)
          ..add(head.buffer.asUint8List())
          ..add(pcm))
        .takeBytes();
  }
}
