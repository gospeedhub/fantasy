import 'package:flutter/material.dart';
import 'dart:async';

class OtpCountdownTimer extends StatefulWidget {
  final int durationInSeconds;
  final VoidCallback? onExpired;
  final VoidCallback? onResend;
  final bool isActive;
  final int resetTrigger; // New parameter to trigger timer reset

  const OtpCountdownTimer({
    super.key,
    required this.durationInSeconds,
    this.onExpired,
    this.onResend,
    this.isActive = false,
    this.resetTrigger = 0,
  });

  @override
  State<OtpCountdownTimer> createState() => _OtpCountdownTimerState();
}

class _OtpCountdownTimerState extends State<OtpCountdownTimer> {
  Timer? _timer;
  late int _remainingSeconds;
  bool _isExpired = false;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.durationInSeconds;
    if (widget.isActive) {
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(OtpCountdownTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // Check if resetTrigger changed to force timer reset
    if (widget.resetTrigger != oldWidget.resetTrigger) {
      print('OtpCountdownTimer: resetTrigger changed from ${oldWidget.resetTrigger} to ${widget.resetTrigger}');
      print('OtpCountdownTimer: Resetting timer to ${widget.durationInSeconds} seconds');
      _resetTimer();
      if (widget.isActive) {
        _startTimer();
      }
    }
    
    // Check if isActive changed
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        _resetTimer();
        _startTimer();
      } else {
        _stopTimer();
      }
    }
  }

  void _startTimer() {
    print('OtpCountdownTimer: _startTimer called, current _remainingSeconds: $_remainingSeconds');
    // Stop any existing timer before starting a new one
    _stopTimer();
    
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          if (_remainingSeconds > 0) {
            _remainingSeconds--;
          } else {
            _isExpired = true;
            _stopTimer();
            widget.onExpired?.call();
          }
        });
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
  }

  void _resetTimer() {
    print('OtpCountdownTimer: _resetTimer called, setting _remainingSeconds to ${widget.durationInSeconds}');
    _remainingSeconds = widget.durationInSeconds;
    _isExpired = false;
  }

  // Public method to reset timer externally
  void resetTimer() {
    _resetTimer();
    if (widget.isActive) {
      _startTimer();
    }
  }

  // Force reset timer - stops current timer and resets state
  void _forceResetTimer() {
    print('OtpCountdownTimer: _forceResetTimer called');
    print('OtpCountdownTimer: Current _remainingSeconds: $_remainingSeconds, _isExpired: $_isExpired');
    _stopTimer();
    _resetTimer();
    print('OtpCountdownTimer: After reset - _remainingSeconds: $_remainingSeconds, _isExpired: $_isExpired');
    if (widget.isActive) {
      // Use a small delay to ensure state is properly updated
      Future.microtask(() {
        if (mounted) {
          print('OtpCountdownTimer: Starting timer after reset');
          _startTimer();
        }
      });
    }
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) {
      return const SizedBox.shrink();
    }

    if (_isExpired) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Code expired',
            style: TextStyle(
              color: Colors.red[600],
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: widget.onResend,
            child: Text(
              'Resend Code',
              style: TextStyle(
                color: Theme.of(context).primaryColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.timer,
          size: 16,
          color: _remainingSeconds <= 30 ? Colors.orange[600] : Colors.grey[600],
        ),
        const SizedBox(width: 4),
        Text(
          'Code expires in ${_formatTime(_remainingSeconds)}',
          style: TextStyle(
            color: _remainingSeconds <= 30 ? Colors.orange[600] : Colors.grey[600],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
