import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';

class SleepTimerSheet {
  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final controller = ctx.watch<FEPlayerController>();
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xF20F172A),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.bedtime_rounded, color: AppTheme.neonCyan, size: 22),
                          SizedBox(width: 10),
                          Text(
                            "Sleep Timer",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      if (controller.sleepTimerOption != SleepTimerOption.off)
                        GestureDetector(
                          onTap: () {
                            controller.setSleepTimer(SleepTimerOption.off);
                            Navigator.pop(ctx);
                          },
                          child: const Text(
                            "Turn Off",
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Automatically pause and shut down playback after:",
                    style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8), fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _TimerPill(
                        label: "15 Minutes",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.min15,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.min15);
                          Navigator.pop(ctx);
                        },
                      ),
                      _TimerPill(
                        label: "30 Minutes",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.min30,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.min30);
                          Navigator.pop(ctx);
                        },
                      ),
                      _TimerPill(
                        label: "45 Minutes",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.min45,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.min45);
                          Navigator.pop(ctx);
                        },
                      ),
                      _TimerPill(
                        label: "60 Minutes",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.min60,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.min60);
                          Navigator.pop(ctx);
                        },
                      ),
                      _TimerPill(
                        label: "End of Track",
                        isSelected: controller.sleepTimerOption == SleepTimerOption.endOfTrack,
                        onTap: () {
                          controller.setSleepTimer(SleepTimerOption.endOfTrack);
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TimerPill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TimerPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected ? AppTheme.accentGradient : null,
          color: isSelected ? null : Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppTheme.neonCyan : Colors.white.withOpacity(0.2),
            width: 1.0,
          ),
          boxShadow: isSelected ? AppTheme.buttonGlow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFFE2E8F0),
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
