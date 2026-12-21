import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';

class SpeedMenu extends StatelessWidget {
  const SpeedMenu({super.key});

  static const List<double> speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0];

  static void show(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Playback Speed',
      barrierColor: Colors.black.withOpacity(0.45),
      transitionDuration: const Duration(milliseconds: 140),
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, _, __) {
        final playbackSpeed = ctx.select<FEPlayerController, double>((c) => c.playbackSpeed);
        final controller = ctx.read<FEPlayerController>();
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Material(
                color: const Color(0xF50B1120),
                borderRadius: BorderRadius.circular(20),
                elevation: 16,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(0.16)),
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
                              Icon(Icons.speed_rounded, color: AppTheme.neonCyan, size: 20),
                              SizedBox(width: 8),
                              Text(
                                "Playback Speed",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                            onPressed: () => Navigator.of(ctx).pop(),
                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: speeds.map((speed) {
                          final isSelected = (playbackSpeed - speed).abs() < 0.01;
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              controller.setPlaybackRate(speed);
                              Navigator.of(ctx).pop();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                gradient: isSelected ? AppTheme.accentGradient : null,
                                color: isSelected ? null : Colors.white.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? AppTheme.neonCyan
                                      : Colors.white.withOpacity(0.16),
                                ),
                                boxShadow: isSelected ? AppTheme.cyanGlow : null,
                              ),
                              child: Text(
                                "${speed}x",
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontFamily: 'monospace',
                                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<FEPlayerController>();

    return PopupMenuButton<double>(
      tooltip: "Playback Speed ([ / ] / Backspace)",
      offset: const Offset(0, -290),
      elevation: 12,
      color: const Color(0xF20B1120),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.white.withOpacity(0.16)),
      ),
      onSelected: (speed) => controller.setPlaybackRate(speed),
      itemBuilder: (BuildContext context) {
        return speeds.map((speed) {
          final isSelected = (controller.playbackSpeed - speed).abs() < 0.01;
          return PopupMenuItem<double>(
            value: speed,
            height: 34,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${speed}x",
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                    color: isSelected ? AppTheme.neonCyan : Colors.white,
                  ),
                ),
                if (isSelected)
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AppTheme.neonCyan,
                  ),
              ],
            ),
          );
        }).toList();
      },
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: controller.playbackSpeed != 1.0
              ? AppTheme.electricBlue.withOpacity(0.28)
              : Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: controller.playbackSpeed != 1.0
                ? AppTheme.neonCyan.withOpacity(0.55)
                : Colors.white.withOpacity(0.16),
          ),
        ),
        child: Center(
          child: Text(
            "${controller.playbackSpeed}x",
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              fontFamily: 'monospace',
              color: controller.playbackSpeed != 1.0 ? AppTheme.neonCyan : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
