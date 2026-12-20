class NotificationSoundOption {
  const NotificationSoundOption({
    required this.id,
    required this.resourceName,
    required this.titleRu,
    required this.titleEn,
    required this.descriptionRu,
    required this.descriptionEn,
  });

  final String id;
  final String resourceName;
  final String titleRu;
  final String titleEn;
  final String descriptionRu;
  final String descriptionEn;
}

const notificationSoundOptions = <NotificationSoundOption>[
  NotificationSoundOption(
    id: 'calm',
    resourceName: 'consist_sound_calm',
    titleRu: 'Calm',
    titleEn: 'Calm',
    descriptionRu: 'Мягкий, спокойный сигнал',
    descriptionEn: 'A soft, calm signal',
  ),
  NotificationSoundOption(
    id: 'pulse',
    resourceName: 'consist_sound_pulse',
    titleRu: 'Pulse',
    titleEn: 'Pulse',
    descriptionRu: 'Короткий ритмичный сигнал',
    descriptionEn: 'A short rhythmic signal',
  ),
  NotificationSoundOption(
    id: 'focus',
    resourceName: 'consist_sound_focus',
    titleRu: 'Focus',
    titleEn: 'Focus',
    descriptionRu: 'Чёткий сигнал для внимания',
    descriptionEn: 'A clear signal for attention',
  ),
  NotificationSoundOption(
    id: 'orbit',
    resourceName: 'consist_sound_orbit',
    titleRu: 'Orbit',
    titleEn: 'Orbit',
    descriptionRu: 'Плавная последовательность нот',
    descriptionEn: 'A smooth sequence of notes',
  ),
  NotificationSoundOption(
    id: 'rise',
    resourceName: 'consist_sound_rise',
    titleRu: 'Rise',
    titleEn: 'Rise',
    descriptionRu: 'Восходящий мотив',
    descriptionEn: 'An ascending motif',
  ),
  NotificationSoundOption(
    id: 'drift',
    resourceName: 'consist_sound_drift',
    titleRu: 'Drift',
    titleEn: 'Drift',
    descriptionRu: 'Мягкий минималистичный сигнал',
    descriptionEn: 'A soft minimalist signal',
  ),
  NotificationSoundOption(
    id: 'bloom',
    resourceName: 'consist_sound_bloom',
    titleRu: 'Bloom',
    titleEn: 'Bloom',
    descriptionRu: 'Тёплый двухтональный акцент',
    descriptionEn: 'A warm two-tone accent',
  ),
  NotificationSoundOption(
    id: 'signal',
    resourceName: 'consist_sound_signal',
    titleRu: 'Signal',
    titleEn: 'Signal',
    descriptionRu: 'Чёткий короткий импульс',
    descriptionEn: 'A crisp short pulse',
  ),
];

class NotificationSoundSelection {
  const NotificationSoundSelection({
    this.soundId = 'calm',
    this.customUri = '',
  });

  final String soundId;
  final String customUri;

  factory NotificationSoundSelection.fromSettings({
    String? soundId,
    String? customUri,
  }) {
    final id = soundId ?? 'calm';
    final uri = customUri?.trim() ?? '';

    if (id == 'custom') {
      return uri.isEmpty
          ? const NotificationSoundSelection()
          : NotificationSoundSelection(soundId: 'custom', customUri: uri);
    }

    final known = notificationSoundOptions.any((option) => option.id == id);
    return known
        ? NotificationSoundSelection(soundId: id)
        : const NotificationSoundSelection();
  }

  bool get isCustom => soundId == 'custom' && customUri.isNotEmpty;

  String get resourceName {
    if (isCustom) return '';
    return notificationSoundOptions
        .firstWhere(
          (option) => option.id == soundId,
          orElse: () => notificationSoundOptions.first,
        )
        .resourceName;
  }

  String channelId(String category) {
    final soundKey = isCustom ? 'custom_${_stableHash(customUri)}' : soundId;
    return 'consist_${category}_v5_$soundKey';
  }

  static String _stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
