
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

class CustomerPresenceService  with WidgetsBindingObserver {
  CustomerPresenceService ._();

  static final CustomerPresenceService  instance = CustomerPresenceService ._();

  Timer? _heartbeat;
  StreamSubscription<User?>? _authSubscription;

  bool _started = false;
  bool _isForeground = true;

  static const Duration heartbeatInterval = Duration(minutes: 1);

  void start() {
    if (_started) return;

    _started = true;
    WidgetsBinding.instance.addObserver(this);

    _isForeground =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

    _authSubscription =
        FirebaseAuth.instance.authStateChanges().listen((user) {
      _heartbeat?.cancel();
      _heartbeat = null;

      if (user != null && _isForeground) {
        _writeLastActive();
        _startHeartbeat();
      }
    });

    if (_isForeground &&
        FirebaseAuth.instance.currentUser != null) {
      _writeLastActive();
      _startHeartbeat();
    }
  }

  void stop() {
    if (!_started) return;

    _started = false;

    _heartbeat?.cancel();
    _heartbeat = null;

    _authSubscription?.cancel();
    _authSubscription = null;

    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;

    if (_isForeground) {
      if (FirebaseAuth.instance.currentUser != null) {
        _writeLastActive();
        _startHeartbeat();
      }
    } else {
      _heartbeat?.cancel();
      _heartbeat = null;
    }
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();

    _heartbeat = Timer.periodic(heartbeatInterval, (_) {
      if (_isForeground &&
          FirebaseAuth.instance.currentUser != null) {
        _writeLastActive();
      }
    });
  }

  Future<void> _writeLastActive() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || !_isForeground) return;

    try {
      await FirebaseFirestore.instance
          .collection('Users')
          .doc(user.uid)
          .set({
        'lastActiveAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (error) {
      debugPrint('[CustomerPresenceService ] $error');
    }
  }
}
