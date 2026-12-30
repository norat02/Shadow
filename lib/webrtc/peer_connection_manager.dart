import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'ice_config.dart';

enum P2PState {
  idle,
  connecting,
  connectedDirect,
  connectedRelay,
  disconnected,
  failed,
}

class PeerConnectionManager {
  RTCPeerConnection? _pc;
  RTCDataChannel? _dc;
  IceConfig config;
  final void Function(String) onMessage;
  final void Function(P2PState) onStateChange;
  final void Function(Map<String, dynamic>) onIceCandidate;
  final void Function(RTCSessionDescription) onLocalDescription;

  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescSet = false;

  final List<Map<String, dynamic>> _localCandidates = [];
  List<Map<String, dynamic>> get localCandidates =>
      List.unmodifiable(_localCandidates);

  bool _usingRelay = false;

  PeerConnectionManager({
    required this.config,
    required this.onMessage,
    required this.onStateChange,
    required this.onIceCandidate,
    required this.onLocalDescription,
  });

  Future<void> init() async {
    _pc = await createPeerConnection(config.toRtcConfig());
    _pc!.onIceCandidate = (RTCIceCandidate c) {
      final m = {
        'candidate': c.candidate,
        'sdpMid': c.sdpMid,
        'sdpMLineIndex': c.sdpMLineIndex,
      };
      _localCandidates.add(m);
      onIceCandidate(m);
      final cand = c.candidate ?? '';
      if (cand.contains('relay')) _usingRelay = true;
    };
    _pc!.onConnectionState = (RTCPeerConnectionState state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        onStateChange(
            _usingRelay ? P2PState.connectedRelay : P2PState.connectedDirect);
      } else if (state ==
              RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        onStateChange(P2PState.disconnected);
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        onStateChange(P2PState.failed);
      } else if (state ==
          RTCPeerConnectionState.RTCPeerConnectionStateConnecting) {
        onStateChange(P2PState.connecting);
      }
    };
    _pc!.onIceConnectionState = (RTCIceConnectionState s) {};
    _pc!.onDataChannel = (RTCDataChannel channel) {
      _attachDataChannel(channel);
    };
  }

  void _attachDataChannel(RTCDataChannel channel) {
    _dc = channel;
    channel.onMessage = (RTCDataChannelMessage msg) {
      if (msg.isBinary) {
        onMessage('BIN:${base64Encode(msg.binary)}');
      } else {
        onMessage(msg.text);
      }
    };
    channel.onDataChannelState = (RTCDataChannelState state) {
      if (state == RTCDataChannelState.RTCDataChannelOpen) {
        onStateChange(
            _usingRelay ? P2PState.connectedRelay : P2PState.connectedDirect);
      }
    };
  }

  Future<void> createOffer() async {
    if (_pc == null) await init();
    _dc = await _pc!.createDataChannel('chat', RTCDataChannelInit());
    _attachDataChannel(_dc!);
    final offer = await _pc!.createOffer();
    await _pc!.setLocalDescription(offer);
    onLocalDescription(offer);
    onStateChange(P2PState.connecting);
  }

  Future<void> handleOffer(RTCSessionDescription offer) async {
    if (_pc == null) await init();
    await _pc!.setRemoteDescription(offer);
    _remoteDescSet = true;
    await _flushPendingCandidates();
    final answer = await _pc!.createAnswer();
    await _pc!.setLocalDescription(answer);
    onLocalDescription(answer);
    onStateChange(P2PState.connecting);
  }

  Future<void> handleAnswer(RTCSessionDescription answer) async {
    await _pc!.setRemoteDescription(answer);
    _remoteDescSet = true;
    await _flushPendingCandidates();
  }

  Future<void> addIceCandidate(Map<String, dynamic> c) async {
    final candidate = RTCIceCandidate(
      c['candidate'] as String?,
      c['sdpMid'] as String?,
      c['sdpMLineIndex'] as int?,
    );
    if (!_remoteDescSet) {
      _pendingCandidates.add(candidate);
      return;
    }
    try {
      await _pc!.addCandidate(candidate);
    } catch (_) {}
  }

  Future<void> _flushPendingCandidates() async {
    for (final c in _pendingCandidates) {
      try {
        await _pc!.addCandidate(c);
      } catch (_) {}
    }
    _pendingCandidates.clear();
  }

  void sendText(String text) {
    if (_dc != null && _dc!.state == RTCDataChannelState.RTCDataChannelOpen) {
      _dc!.send(RTCDataChannelMessage(text));
    }
  }

  void sendBinary(Uint8List data) {
    if (_dc != null && _dc!.state == RTCDataChannelState.RTCDataChannelOpen) {
      _dc!.send(RTCDataChannelMessage.fromBinary(data));
    }
  }

  bool get isOpen =>
      _dc != null && _dc!.state == RTCDataChannelState.RTCDataChannelOpen;

  bool get usingRelay => _usingRelay;

  Future<void> waitForIceGatheringComplete(
      {Duration timeout = const Duration(seconds: 8)}) async {
    if (_pc == null) return;
    if (_pc!.iceGatheringState ==
        RTCIceGatheringState.RTCIceGatheringStateComplete) {
      return;
    }
    final completer = Completer<void>();
    _pc!.onIceGatheringState = (RTCIceGatheringState state) {
      if (state == RTCIceGatheringState.RTCIceGatheringStateComplete &&
          !completer.isCompleted) {
        completer.complete();
      }
    };
    try {
      await completer.future.timeout(timeout);
    } catch (_) {}
  }

  Future<void> close() async {
    try {
      await _dc?.close();
    } catch (_) {}
    try {
      await _pc?.close();
    } catch (_) {}
    _dc = null;
    _pc = null;
    _remoteDescSet = false;
    _pendingCandidates.clear();
    onStateChange(P2PState.idle);
  }
}
