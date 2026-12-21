import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';

class SleepTimerSheet {
  static void show(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Sleep Timer',
      barrierColor: Colors.black.withOpacity(0.45),
      transitionDuration: const Duration(milliseconds: 150),
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.14),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, _, __) {
        final sleepOption = ctx.select<FEPlayerController, SleepTimerOption>(
          (c) => c.sleepTimerOption,
        );
        final controller = ctx.read<FEPlayerController>();

        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Material(
              color: const Color(0xF50F172A),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              elevation: 20,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border.all(color: Colors.white.withOpacity(0.18)),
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
                        if (sleepOption != SleepTimerOption.off)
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
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _TimerPill(
                          label: "15 Minutes",
                          isSelected: sleepOption == SleepTimerOption.min15,
                          onTap: () {
                            controller.setSleepTimer(SleepTimerOption.min15);
                            Navigator.pop(ctx);
                          },
                        ),
                        _TimerPill(
                          label: "30 Minutes",
                          isSelected: sleepOption == SleepTimerOption.min30,
                          onTap: () {
                            controller.setSleepTimer(SleepTimerOption.min30);
                            Navigator.pop(ctx);
                          },
                        ),
                        _TimerPill(
                          label: "45 Minutes",
                          isSelected: sleepOption == SleepTimerOption.min45,
                          onTap: () {
                            controller.setSleepTimer(SleepTimerOption.min45);
                            Navigator.pop(ctx);
                          },
                        ),
                        _TimerPill(
                          label: "60 Minutes",
                          isSelected: sleepOption == SleepTimerOption.min60,
                          onTap: () {
                            controller.setSleepTimer(SleepTimerOption.min60);
                            Navigator.pop(ctx);
                          },
                        ),
                        _TimerPill(
                          label: "End of Track",
                          isSelected: sleepOption == SleepTimerOption.endOfTrack,
                          onTap: () {
                            controller.setSleepTimer(SleepTimerOption.endOfTrack);
                            Navigator.pop(ctx);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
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
