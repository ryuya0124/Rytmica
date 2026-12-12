import 'dart:async';

import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'metronome_method_channel.dart';

abstract class MetronomePlatform extends PlatformInterface {
  /// Constructs a MetronomePlatform.
  MetronomePlatform() : super(token: _token);

  static final Object _token = Object();

  static MetronomePlatform _instance = MethodChannelMetronome();

  /// The default instance of [MetronomePlatform] to use.
  ///
  /// Defaults to [MethodChannelMetronome].
  static MetronomePlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [MetronomePlatform] when
  /// they register themselves.
  static set instance(MetronomePlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  final StreamController<int> tickController =
      StreamController<int>.broadcast();

  Future<void> init(
    String mainPath, {
    String accentedPath = '',
    double bpm = 120,
    int volume = 50,
    bool enableTickCallback = false,
    int timeSignature = 4,
    int sampleRate = 44100,
    bool manageAudioSession = true,
  }) {
    throw UnimplementedError('init() has not been implemented.');
  }

  Future<void> play() {
    throw UnimplementedError('play() has not been implemented.');
  }

  Future<void> pause() {
    throw UnimplementedError('pause() has not been implemented.');
  }

  Future<void> stop() {
    throw UnimplementedError('stop() has not been implemented.');
  }

  Future<int?> getVolume() {
    throw UnimplementedError('getVolume() has not been implemented.');
  }

  Future<void> setVolume(int volume) {
    throw UnimplementedError('setVolume() has not been implemented.');
  }

  Future<bool?> isPlaying() {
    throw UnimplementedError('isPlaying() has not been implemented.');
  }

  Future<void> setAudioFile({
    String mainPath = '',
    String accentedPath = '',
  }) {
    throw UnimplementedError('setAudioFile() has not been implemented.');
  }

  Future<void> setBPM(double bpm) {
    throw UnimplementedError('setBPM() has not been implemented.');
  }

  Future<double?> getBPM() {
    throw UnimplementedError('getBPM() has not been implemented.');
  }

  Future<void> setTimeSignature(int timeSignature) {
    throw UnimplementedError('setTimeSignature() has not been implemented.');
  }

  Future<int?> getTimeSignature() {
    throw UnimplementedError('getTimeSignature() has not been implemented.');
  }

  Future<void> destroy() {
    throw UnimplementedError('destroy() has not been implemented.');
  }
}
