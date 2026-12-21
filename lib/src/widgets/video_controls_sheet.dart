import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../controllers/player_controller.dart';

class VideoControlsSheet extends StatelessWidget {
  const VideoControlsSheet({super.key});

  static void show(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Video Engine Controls',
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
      pageBuilder: (_, __, ___) => const VideoControlsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Select only engine/equalizer properties so playback position ticks never rebuild this dialog
    context.select<FEPlayerController, String>((c) =>
        '${c.videoBrightness}|${c.contrast}|${c.gamma}|${c.saturation}|'
        '${c.videoZoom}|${c.aspectRatioLabel}|${c.videoRotate}|'
        '${c.subDelay}|${c.audioDelay}|${c.abLoopA}|${c.abLoopB}|'
        '${c.loopFile}|${c.hwdecEnabled}|${c.deinterlaceEnabled}|'
        '${c.debandEnabled}|${c.alwaysOnTop}');
    final c = context.read<FEPlayerController>();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
          child: Material(
            color: const Color(0xF50B1120),
            borderRadius: BorderRadius.circular(22),
            elevation: 20,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Colors.white.withOpacity(0.16),
                  width: 1.2,
                ),
              ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 18, 14, 12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.electricBlue.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: AppTheme.neonCyan,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "FE Player • Video Engine Controls",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  "Live video equalizer, geometry, sync & filters",
                                  style: TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: Colors.white.withOpacity(0.1)),

                    // Scrollable Body
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Video Equalizer
                            _SectionHeader(
                              title: "VIDEO EQUALIZER",
                              actionLabel: "Reset EQ",
                              onAction: () => c.resetVideoEqualizer(),
                            ),
                            const SizedBox(height: 8),
                            _SliderRow(
                              icon: Icons.brightness_6_rounded,
                              label: "Brightness",
                              valueLabel: "${c.videoBrightness > 0 ? '+' : ''}${c.videoBrightness}",
                              value: c.videoBrightness.toDouble(),
                              min: -100,
                              max: 100,
                              onChanged: (v) => c.setVideoBrightness(v.round()),
                            ),
                            _SliderRow(
                              icon: Icons.contrast_rounded,
                              label: "Contrast",
                              valueLabel: "${c.contrast > 0 ? '+' : ''}${c.contrast}",
                              value: c.contrast.toDouble(),
                              min: -100,
                              max: 100,
                              onChanged: (v) => c.setContrast(v.round()),
                            ),
                            _SliderRow(
                              icon: Icons.tonality_rounded,
                              label: "Gamma",
                              valueLabel: "${c.gamma > 0 ? '+' : ''}${c.gamma}",
                              value: c.gamma.toDouble(),
                              min: -100,
                              max: 100,
                              onChanged: (v) => c.setGamma(v.round()),
                            ),
                            _SliderRow(
                              icon: Icons.color_lens_rounded,
                              label: "Saturation",
                              valueLabel: "${c.saturation > 0 ? '+' : ''}${c.saturation}",
                              value: c.saturation.toDouble(),
                              min: -100,
                              max: 100,
                              onChanged: (v) => c.setSaturation(v.round()),
                            ),

                            const SizedBox(height: 18),

                            // 2. Video Geometry & Transform
                            _SectionHeader(
                              title: "VIDEO GEOMETRY",
                              actionLabel: "Reset View",
                              onAction: () => c.resetVideoGeometry(),
                            ),
                            const SizedBox(height: 8),
                            _SliderRow(
                              icon: Icons.zoom_in_rounded,
                              label: "Zoom",
                              valueLabel: "${(c.videoZoom * 100).round()}%",
                              value: c.videoZoom,
                              min: -1.0,
                              max: 2.0,
                              onChanged: (v) => c.setZoom(v),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _ActionChip(
                                  icon: Icons.aspect_ratio_rounded,
                                  label: "Aspect: ${c.aspectRatioLabel}",
                                  active: c.aspectRatioLabel != 'Auto',
                                  onTap: () => c.cycleAspectRatio(),
                                ),
                                _ActionChip(
                                  icon: Icons.rotate_right_rounded,
                                  label: "Rotate: ${c.videoRotate}°",
                                  active: c.videoRotate != 0,
                                  onTap: () => c.rotateVideo90(),
                                ),
                                _ActionChip(
                                  icon: Icons.skip_previous_rounded,
                                  label: "Frame -1",
                                  onTap: () => c.frameStep(forward: false),
                                ),
                                _ActionChip(
                                  icon: Icons.skip_next_rounded,
                                  label: "Frame +1",
                                  onTap: () => c.frameStep(forward: true),
                                ),
                              ],
                            ),

                            const SizedBox(height: 18),

                            // 3. Audio / Subtitle Sync
                            const _SectionHeader(title: "SYNC & LOOP"),
                            const SizedBox(height: 10),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                if (constraints.maxWidth < 300) {
                                  return Column(
                                    children: [
                                      _StepperBox(
                                        label: "Sub Delay",
                                        valueText: "${c.subDelay >= 0 ? '+' : ''}${c.subDelay.toStringAsFixed(1)}s",
                                        onMinus: () => c.adjustSubDelay(-0.1),
                                        onPlus: () => c.adjustSubDelay(0.1),
                                      ),
                                      const SizedBox(height: 8),
                                      _StepperBox(
                                        label: "Audio Delay",
                                        valueText: "${c.audioDelay >= 0 ? '+' : ''}${c.audioDelay.toStringAsFixed(1)}s",
                                        onMinus: () => c.adjustAudioDelay(-0.1),
                                        onPlus: () => c.adjustAudioDelay(0.1),
                                      ),
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(
                                      child: _StepperBox(
                                        label: "Sub Delay",
                                        valueText: "${c.subDelay >= 0 ? '+' : ''}${c.subDelay.toStringAsFixed(1)}s",
                                        onMinus: () => c.adjustSubDelay(-0.1),
                                        onPlus: () => c.adjustSubDelay(0.1),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _StepperBox(
                                        label: "Audio Delay",
                                        valueText: "${c.audioDelay >= 0 ? '+' : ''}${c.audioDelay.toStringAsFixed(1)}s",
                                        onMinus: () => c.adjustAudioDelay(-0.1),
                                        onPlus: () => c.adjustAudioDelay(0.1),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _ActionChip(
                                  icon: Icons.repeat_rounded,
                                  label: c.abLoopA == null
                                      ? "A-B Loop: Off"
                                      : (c.abLoopB == null ? "A-B: Set B" : "A-B: Active"),
                                  active: c.abLoopA != null,
                                  onTap: () => c.toggleABLoop(),
                                ),
                                _ActionChip(
                                  icon: Icons.loop_rounded,
                                  label: "Loop File: ${c.loopFile ? 'ON' : 'OFF'}",
                                  active: c.loopFile,
                                  onTap: () => c.toggleLoopFile(),
                                ),
                                _ActionChip(
                                  icon: Icons.camera_alt_rounded,
                                  label: "Screenshot",
                                  onTap: () => c.takeScreenshot(includeSubtitles: true),
                                ),
                              ],
                            ),

                            const SizedBox(height: 18),

                            // 4. Engine Filters
                            const _SectionHeader(title: "VIDEO ENGINE FILTERS"),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _ActionChip(
                                  icon: Icons.memory_rounded,
                                  label: "HWDec: ${c.hwdecEnabled ? 'AUTO' : 'OFF'}",
                                  active: c.hwdecEnabled,
                                  onTap: () => c.toggleHwdec(),
                                ),
                                _ActionChip(
                                  icon: Icons.deblur_rounded,
                                  label: "Deinterlace: ${c.deinterlaceEnabled ? 'ON' : 'OFF'}",
                                  active: c.deinterlaceEnabled,
                                  onTap: () => c.toggleDeinterlace(),
                                ),
                                _ActionChip(
                                  icon: Icons.gradient_rounded,
                                  label: "Deband: ${c.debandEnabled ? 'ON' : 'OFF'}",
                                  active: c.debandEnabled,
                                  onTap: () => c.toggleDeband(),
                                ),
                                _ActionChip(
                                  icon: Icons.push_pin_rounded,
                                  label: "Always On Top",
                                  active: c.alwaysOnTop,
                                  onTap: () => c.toggleAlwaysOnTop(),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.neonCyan,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        if (actionLabel != null && onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  const _SliderRow({
    required this.icon,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 290;
          return Row(
            children: [
              Icon(icon, size: 16, color: Colors.white70),
              const SizedBox(width: 6),
              SizedBox(
                width: narrow ? 58 : 74,
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 3.5,
                    activeTrackColor: AppTheme.neonCyan,
                    inactiveTrackColor: Colors.white.withOpacity(0.14),
                    thumbColor: Colors.white,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                  ),
                  child: Slider(
                    value: value.clamp(min, max),
                    min: min,
                    max: max,
                    onChanged: onChanged,
                  ),
                ),
              ),
              SizedBox(
                width: narrow ? 36 : 44,
                child: Text(
                  valueLabel,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: AppTheme.neonCyan,
                    fontSize: 11,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ActionChip({
    required this.icon,
    required this.label,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? AppTheme.electricBlue.withOpacity(0.28)
              : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active
                ? AppTheme.neonCyan.withOpacity(0.6)
                : Colors.white.withOpacity(0.12),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? AppTheme.neonCyan : Colors.white70),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperBox extends StatelessWidget {
  final String label;
  final String valueText;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  const _StepperBox({
    required this.label,
    required this.valueText,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                Text(
                  valueText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.remove_rounded, size: 16, color: Colors.white70),
            onPressed: onMinus,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded, size: 16, color: AppTheme.neonCyan),
            onPressed: onPlus,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}
