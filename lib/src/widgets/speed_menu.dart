import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';

class SpeedMenu extends StatelessWidget {
  const SpeedMenu({super.key});

  static const List<double> speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0];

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
