import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../domain/models/appointment.dart';

/// Screen for joining and participating in a video consultation room.
class VideoCallScreen extends StatefulWidget {
  /// Creates a [VideoCallScreen] for [appointmentId].
  const VideoCallScreen({
    required this.appointmentId,
    this.appointment,
    super.key,
  });

  final String appointmentId;
  final Appointment? appointment;

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  final _repository = AppointmentRepository();

  bool _isConnecting = true;
  bool _inCall = false;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = true;
  String? _statusMessage;
  Map<String, dynamic>? _tokenData;
  int _elapsedSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _joinRoom();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _joinRoom() async {
    setState(() {
      _isConnecting = true;
      _statusMessage = null;
    });

    try {
      final data = await _repository.getVideoToken(widget.appointmentId);
      if (!mounted) return;
      _startCall(tokenData: data);
    } catch (error) {
      if (!mounted) return;
      // On token failure (e.g. room not yet open), stay in the waiting room with retry/preview options.
      setState(() {
        _isConnecting = false;
        _inCall = false;
        _statusMessage = error.toString();
      });
    }
  }

  void _startCall({Map<String, dynamic>? tokenData}) {
    // Cancel any existing timer before starting a fresh call-duration counter.
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
    setState(() {
      _tokenData = tokenData;
      _isConnecting = false;
      _inCall = true;
      _elapsedSeconds = 0;
    });
  }

  void _endCall() {
    _timer?.cancel();
    if (mounted) context.pop();
  }

  String get _formattedDuration {
    final mins = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appointment = widget.appointment;
    final peerName =
        appointment?.doctor?.name ?? appointment?.patientName ?? 'Consultation';
    final channel =
        _tokenData?['roomChannel']?.toString() ??
        appointment?.roomChannel ??
        // Fall back to a deterministic local channel name when no server channel is available.
        'room_${widget.appointmentId.substring(0, 8)}';

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(_inCall ? 'Video Consultation' : 'Waiting Room'),
        actions: [
          if (_inCall)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _formattedDuration,
                    style: const TextStyle(
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _isConnecting
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: AppSpacing.md),
                  Text(
                    'Connecting to secure consultation room...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            )
          : !_inCall
          ? _buildWaitingRoom(theme, peerName, channel)
          : _buildActiveCall(theme, peerName, channel),
    );
  }

  Widget _buildWaitingRoom(ThemeData theme, String peerName, String channel) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_outlined,
              size: 72,
              color: Colors.white70,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              peerName,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _statusMessage ??
                  'Waiting for consultation window to open.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white70,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Channel: $channel',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.white54,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              onPressed: _joinRoom,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry Join'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white38),
              ),
              onPressed: () => _startCall(),
              icon: const Icon(Icons.video_call),
              label: const Text('Enter Test Call Room'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveCall(ThemeData theme, String peerName, String channel) {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF173024),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: Colors.teal.shade700,
                        child: Text(
                          peerName.isNotEmpty ? peerName[0].toUpperCase() : 'D',
                          style: const TextStyle(
                            fontSize: 36,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        peerName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _tokenData != null
                            ? 'Encrypted Agora Room Connected ($channel)'
                            : 'Local Preview Room ($channel)',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Container(
                    width: 108,
                    height: 144,
                    decoration: BoxDecoration(
                      color: _isCameraOff
                          ? Colors.black87
                          : const Color(0xFF234B38),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white30),
                    ),
                    child: Center(
                      child: Icon(
                        _isCameraOff
                            ? Icons.videocam_off
                            : Icons.person_outline,
                        color: Colors.white70,
                        size: 36,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _CallControlButton(
                  icon: _isMuted ? Icons.mic_off : Icons.mic,
                  label: _isMuted ? 'Unmute' : 'Mute',
                  active: _isMuted,
                  onTap: () => setState(() => _isMuted = !_isMuted),
                ),
                _CallControlButton(
                  icon: _isCameraOff ? Icons.videocam_off : Icons.videocam,
                  label: _isCameraOff ? 'Cam On' : 'Cam Off',
                  active: _isCameraOff,
                  onTap: () => setState(() => _isCameraOff = !_isCameraOff),
                ),
                _CallControlButton(
                  icon: _isSpeakerOn ? Icons.volume_up : Icons.volume_off,
                  label: 'Speaker',
                  active: _isSpeakerOn,
                  onTap: () => setState(() => _isSpeakerOn = !_isSpeakerOn),
                ),
                _CallControlButton(
                  icon: Icons.call_end,
                  label: 'End',
                  isDanger: true,
                  onTap: _endCall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CallControlButton extends StatelessWidget {
  const _CallControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.isDanger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final bg = isDanger
        ? Colors.redAccent
        : active
        ? Colors.white24
        : Colors.white12;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(30),
          child: CircleAvatar(
            radius: 26,
            backgroundColor: bg,
            child: Icon(icon, color: Colors.white),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }
}
