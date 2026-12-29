enum SignalType { offer, answer, iceCandidate, bye }

class SignalMessage {
  final SignalType type;
  final String fromId;
  final String toId;
  final String payload;
  final int timestamp;

  const SignalMessage({
    required this.type,
    required this.fromId,
    required this.toId,
    required this.payload,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'from': fromId,
        'to': toId,
        'payload': payload,
        'ts': timestamp,
      };

  factory SignalMessage.fromJson(Map<String, dynamic> j) => SignalMessage(
        type: SignalType.values.firstWhere((e) => e.name == j['type']),
        fromId: j['from'] as String,
        toId: j['to'] as String,
        payload: j['payload'] as String,
        timestamp: j['ts'] as int,
      );
}
