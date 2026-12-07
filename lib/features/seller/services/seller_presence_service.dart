import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

class SellerPresenceService with WidgetsBindingObserver {
  SellerPresenceService._();

  static final SellerPresenceService instance = SellerPresenceService._();

  Timer? _heartbeat;
  bool _started = false;
  bool _isForeground = true;

  static const Duration heartbeatInterval = Duration(minutes: 1);

  void start() {
    if (_started) return;

    _started = true;
    WidgetsBinding.instance.addObserver(this);

    _isForeground = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

    if (_isForeground) {
      _writeLastActive();
      _startHeartbeat();
    }
  }

  void stop() {
    if (!_started) return;

    _started = false;
    _heartbeat?.cancel();
    _heartbeat = null;

    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;

    _isForeground = resumed;

    if (resumed) {
      _writeLastActive();
      _startHeartbeat();
    } else {
      _heartbeat?.cancel();
      _heartbeat = null;
    }
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();

    _heartbeat = Timer.periodic(heartbeatInterval, (_) {
      if (_isForeground) {
        _writeLastActive();
      }
    });
  }

  Future<void> _writeLastActive() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || !_isForeground) return;

    try {
      await FirebaseFirestore.instance.collection('Users').doc(user.uid).set({
        'lastActiveAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (error) {
      // Không làm gián đoạn ứng dụng nếu cập nhật presence thất bại.
      debugPrint('[SellerPresence] $error');
    }
  }
}
