import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';

class VolumeControl extends StatelessWidget {
  const VolumeControl({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<FEPlayerController>();
    final volume = controller.isMuted ? 0.0 : controller.volume;
    final pct = (volume * 100).round();

    IconData volumeIcon;
    if (volume == 0) {
      volumeIcon = Icons.volume_off_rounded;
    } else if (volume < 0.5) {
      volumeIcon = Icons.volume_down_rounded;
    } else {
      volumeIcon = Icons.volume_up_rounded;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: controller.isMuted ? "Unmute (M)" : "Mute (M)",
          child: InkWell(
            onTap: () => controller.toggleMute(),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                volumeIcon,
                color: pct > 100 ? AppTheme.neonCyan : Colors.white.withOpacity(0.9),
                size: 20,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 82,
          child: SliderTheme(
            data: SliderThemeData(
              trackHeight: 3.5,
              activeTrackColor: pct > 100 ? AppTheme.neonCyan : AppTheme.electricBlueLight,
              inactiveTrackColor: Colors.white.withOpacity(0.2),
              thumbColor: Colors.white,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
            ),
            child: Slider(
              value: volume.clamp(0.0, FEPlayerController.maxVolume),
              min: 0.0,
              max: FEPlayerController.maxVolume,
              onChanged: (val) => controller.setVolume(val),
            ),
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(
            "$pct%",
            style: TextStyle(
              color: pct > 100 ? AppTheme.neonCyan : Colors.white70,
              fontSize: 11,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
