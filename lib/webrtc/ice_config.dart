class IceConfig {
  final List<String> stunServers;
  final List<Map<String, dynamic>> turnServers;
  final bool allowRelay;

  const IceConfig({
    this.stunServers = const [
      'stun:stun.l.google.com:19302',
      'stun:stun1.l.google.com:19302',
    ],
    this.turnServers = const [],
    this.allowRelay = false,
  });

  Map<String, dynamic> toRtcConfig() => {
        'iceServers': [
          {'urls': stunServers},
          ...turnServers,
        ],
        'sdpSemantics': 'unified-plan',
      };
}
