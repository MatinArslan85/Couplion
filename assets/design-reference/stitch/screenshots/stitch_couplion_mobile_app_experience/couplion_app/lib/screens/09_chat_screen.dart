import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/presence_indicators.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _inputController = TextEditingController();
  final List<_ChatMessage> _messages = [
    _ChatMessage(
      text: 'Just saw the coffee shop we stopped at on our first road trip. Thinking of you ❤️',
      time: '10:14 AM',
      isMe: false,
      reactions: ['✨', '🥰'],
    ),
    _ChatMessage(
      imageAsset: 'assets/images/coffee_house.jpg',
      location: 'Half Moon Bay Roasters',
      caption: '“Our corner table is empty right now...”',
      time: '10:15 AM',
      isMe: false,
    ),
    _ChatMessage(
      text: 'I was just thinking about that hazelnut latte! Let’s go this weekend?',
      time: '10:16 AM',
      isMe: true,
      partnerReaction: 'Liam',
    ),
    _ChatMessage(
      isVoiceNote: true,
      duration: '0:14',
      time: '10:17 AM',
      isMe: true,
    ),
    _ChatMessage(
      isPoke: true,
      pokeTitle: 'Elena sent a Gentle Squeeze',
      pokeSubtitle: 'Felt on Liam’s phone with warm haptics',
      time: '10:18 AM',
      isMe: true,
    ),
  ];

  bool _isPlayingVoice = false;
  bool _pokePulsing = false;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(
        _ChatMessage(
          text: text,
          time: '10:20 AM',
          isMe: true,
        ),
      );
      _inputController.clear();
    });
  }

  void _triggerPoke() {
    HapticFeedback.heavyImpact();
    setState(() => _pokePulsing = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Love Poke sent! Gentle heartbeat felt on Liam’s device ❤️'),
        duration: Duration(seconds: 2),
      ),
    );
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _pokePulsing = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Sub-Header Presence Bar
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.margin,
            vertical: AppSpacing.xs,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.input),
              boxShadow: AppShadows.level1,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Stack(
                      children: [
                        ClipOval(
                          child: Image.asset(
                            'assets/images/liam_chat.jpg',
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: AppColors.tertiaryContainer,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.surfaceContainerLow, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Liam',
                              style: AppText.headlineSm.c(AppColors.onSurface).semi,
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.favorite_rounded,
                              size: 14,
                              color: AppColors.secondary,
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const PulseDot(size: 6, color: AppColors.secondary),
                            const SizedBox(width: 4),
                            Text(
                              'Typing a thought...',
                              style: AppText.labelMd.c(AppColors.secondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                InkWell(
                  onTap: _triggerPoke,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryFixed.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sensors_rounded,
                          size: 16,
                          color: _pokePulsing ? AppColors.secondary : AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Love Poke',
                          style: AppText.labelSm.c(AppColors.onSecondaryFixed).semi,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Message Stream
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.margin,
              vertical: AppSpacing.sm,
            ),
            children: [
              // Date divider
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Text(
                    'TODAY, OCTOBER 24',
                    style: AppText.labelSm
                        .c(AppColors.outline)
                        .semi
                        .tracking(1.0),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              for (final msg in _messages) ...[
                _buildMessageBubble(msg),
                const SizedBox(height: 12),
              ],

              // Liam is typing indicator
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Liam is typing',
                          style: AppText.labelSm.c(AppColors.secondary).w(FontWeight.w500),
                        ),
                        const SizedBox(width: 6),
                        const TypingDots(size: 4, color: AppColors.secondary),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Bottom Input Deck
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.margin, vertical: 6),
          color: AppColors.surface.withValues(alpha: 0.95),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Quick Response Mood Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildMoodChip('☕', 'Count me in!'),
                    const SizedBox(width: 6),
                    _buildMoodChip('❤️', 'Miss you more'),
                    const SizedBox(width: 6),
                    _buildMoodChip('📍', 'Saturday at 11?'),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Main Input Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x146F3448),
                      offset: Offset(0, 4),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.add_photo_alternate_rounded,
                        color: AppColors.outline,
                        size: 22,
                      ),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Photo attachment opened')),
                        );
                      },
                    ),
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        style: AppText.bodyMd.c(AppColors.onSurface),
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: 'Share a thought with Liam...',
                          hintStyle: AppText.bodyMd.c(AppColors.outline),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                      ),
                    ),
                    // Quick haptic pulse shortcut
                    IconButton(
                      icon: const Icon(
                        Icons.sensors_rounded,
                        color: AppColors.secondary,
                        size: 22,
                      ),
                      onPressed: _triggerPoke,
                    ),
                    // Send button
                    GestureDetector(
                      onTap: _sendMessage,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: AppShadows.level1,
                        ),
                        child: const Icon(
                          Icons.arrow_upward_rounded,
                          size: 20,
                          color: AppColors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMoodChip(String emoji, String text) {
    return InkWell(
      onTap: () {
        _inputController.text = text;
      },
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.full),
          boxShadow: AppShadows.level1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 4),
            Text(text, style: AppText.labelSm.c(AppColors.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(_ChatMessage msg) {
    if (msg.isPoke) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.secondaryFixed.withValues(alpha: 0.3),
              AppColors.surfaceContainerLow,
              AppColors.secondaryFixed.withValues(alpha: 0.3),
            ],
          ),
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: AppShadows.level1,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.secondaryFixed,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.vibration_rounded, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    msg.pokeTitle ?? '',
                    style: AppText.labelLg.c(AppColors.onSurface).semi,
                  ),
                  Text(
                    msg.pokeSubtitle ?? '',
                    style: AppText.bodySm.c(AppColors.secondary),
                  ),
                ],
              ),
            ),
            Text(msg.time, style: AppText.labelSm.c(AppColors.outline)),
          ],
        ),
      );
    }

    if (msg.imageAsset != null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 260,
          margin: const EdgeInsets.only(left: 32),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: AppShadows.level1,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Image.asset(
                    msg.imageAsset!,
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.black54, Colors.transparent],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            msg.location ?? '',
                            style: AppText.labelSm.c(Colors.white).semi,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      msg.caption ?? '',
                      style: AppText.labelSm.c(AppColors.onSurfaceVariant).italic,
                    ),
                    Text(msg.time, style: AppText.labelSm.c(AppColors.outline)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (msg.isVoiceNote) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          width: 240,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primaryContainer.withValues(alpha: 0.92),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(AppRadius.card),
              topRight: Radius.circular(AppRadius.card),
              bottomLeft: Radius.circular(AppRadius.card),
              bottomRight: Radius.circular(AppRadius.sm),
            ),
            boxShadow: AppShadows.primaryGlow,
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => setState(() => _isPlayingVoice = !_isPlayingVoice),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isPlayingVoice ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Waveform representation
                    Row(
                      children: List.generate(12, (index) {
                        final heights = [8.0, 14.0, 20.0, 12.0, 16.0, 8.0, 16.0, 20.0, 12.0, 8.0, 16.0, 10.0];
                        return Container(
                          width: 3,
                          height: heights[index],
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: index % 2 == 0
                                ? AppColors.onPrimary
                                : AppColors.secondaryContainer,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          msg.duration ?? '0:14',
                          style: AppText.labelSm.c(AppColors.onPrimaryContainer),
                        ),
                        Row(
                          children: [
                            Text(msg.time, style: AppText.labelSm.c(AppColors.onPrimaryContainer)),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.done_all_rounded,
                              size: 14,
                              color: AppColors.secondaryContainer,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (msg.isMe) {
      return Align(
        alignment: Alignment.centerRight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 270),
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(AppRadius.card),
                  topRight: Radius.circular(AppRadius.card),
                  bottomLeft: Radius.circular(AppRadius.card),
                  bottomRight: Radius.circular(AppRadius.sm),
                ),
                boxShadow: AppShadows.primaryGlow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    msg.text ?? '',
                    style: AppText.bodyMd.c(AppColors.onPrimary),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        msg.time,
                        style: AppText.labelSm.c(AppColors.onPrimaryContainer),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.done_all_rounded,
                        size: 14,
                        color: AppColors.secondaryContainer,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (msg.partnerReaction != null)
              Positioned(
                bottom: -8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    boxShadow: AppShadows.level1,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.favorite_rounded,
                        size: 12,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        msg.partnerReaction!,
                        style: AppText.labelSm.c(AppColors.onSurfaceVariant).semi,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // Received message (Liam)
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ClipOval(
            child: Image.asset(
              'assets/images/liam_thumb.jpg',
              width: 24,
              height: 24,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                constraints: const BoxConstraints(maxWidth: 260),
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(AppRadius.card),
                    topRight: Radius.circular(AppRadius.card),
                    bottomRight: Radius.circular(AppRadius.card),
                    bottomLeft: Radius.circular(AppRadius.sm),
                  ),
                  boxShadow: AppShadows.level1,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.text ?? '',
                      style: AppText.bodyMd.c(AppColors.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(msg.time, style: AppText.labelSm.c(AppColors.outline)),
                  ],
                ),
              ),
              if (msg.reactions != null)
                Positioned(
                  bottom: -8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      boxShadow: AppShadows.level1,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final r in msg.reactions!) Text(r, style: const TextStyle(fontSize: 11)),
                        const SizedBox(width: 4),
                        Text(
                          '${msg.reactions!.length}',
                          style: AppText.labelSm.c(AppColors.primary).semi,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  _ChatMessage({
    this.text,
    required this.time,
    required this.isMe,
    this.imageAsset,
    this.location,
    this.caption,
    this.isVoiceNote = false,
    this.duration,
    this.isPoke = false,
    this.pokeTitle,
    this.pokeSubtitle,
    this.reactions,
    this.partnerReaction,
  });

  final String? text;
  final String time;
  final bool isMe;
  final String? imageAsset;
  final String? location;
  final String? caption;
  final bool isVoiceNote;
  final String? duration;
  final bool isPoke;
  final String? pokeTitle;
  final String? pokeSubtitle;
  final List<String>? reactions;
  final String? partnerReaction;
}
