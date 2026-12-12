import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notes.dart';
import 'judgment.dart';

class SettingsModel extends ChangeNotifier {
  String selectedUnit = 'auto';
  String selectedTimeScale = '1s';
  //小数の桁数設定
  int numDecimal = 2;
  //+-ボタンの増減値
  double deltaValue = 1;
  //Material You
  bool useMaterialYou = false;
  bool isDynamicColorAvailable = false;

  // 判定プリセット
  List<JudgmentPreset> customJudgmentPresets = [];
  Set<String> hiddenJudgmentPresetIds = {};

  // 動的カラー利用可否を設定
  void setDynamicColorAvailability(bool isAvailable) {
    isDynamicColorAvailable = !isAvailable;
  }

  // カスタムノートのリストを保持
  List<NoteData> customNotes = [];

  List<NoteData> get allNotes => [...notes, ...customNotes];

  NoteData findNoteData(String name) => allNotes.firstWhere(
    (note) => note.name == name,
    orElse: () => notes.firstWhere((note) => note.name == 'quarter_note'),
  );

  String _uniqueName(String name) {
    var candidate = name;
    var suffix = 2;
    while (enabledNotes.containsKey(candidate)) {
      candidate = '$name ($suffix)';
      suffix++;
    }
    return candidate;
  }

  Map<String, bool> enabledNotes = {for (final note in notes) note.name: true};

  static const maxDecimals = 20; // toStringAsFixed の上限

  String formatNoteDuration(double bpm, NoteData note) {
    final ms = calculateNoteLength(
      60000 / bpm,
      note.note,
      isDotted: note.dotted,
    );
    final unit = selectedUnit == 'auto'
        ? (ms >= 1000
              ? 's'
              : ms >= 1
              ? 'ms'
              : 'µs')
        : selectedUnit;
    final value = switch (unit) {
      's' => ms / 1000,
      'µs' => ms * 1000,
      _ => ms,
    };
    return '${value.toStringAsFixed(numDecimal)} $unit';
  }

  SettingsModel();

  // 初期化メソッド（外部から呼び出す）
  Future<void> initialize() async {
    await _loadSettings();
  }

  List<JudgmentPreset> get allJudgmentPresets => [
    ...defaultJudgmentPresets,
    ...customJudgmentPresets,
  ];

  List<JudgmentPreset> get visibleJudgmentPresets => allJudgmentPresets
      .where((preset) => !hiddenJudgmentPresetIds.contains(preset.id))
      .toList();

  Map<String, List<JudgmentPreset>> get judgmentPresetsByGame =>
      _groupPresets(allJudgmentPresets);

  Map<String, List<JudgmentPreset>> get visibleJudgmentPresetsByGame =>
      _groupPresets(visibleJudgmentPresets);

  Map<String, List<JudgmentPreset>> _groupPresets(
    List<JudgmentPreset> presets,
  ) {
    final Map<String, List<JudgmentPreset>> grouped = {};
    for (final preset in presets) {
      grouped.putIfAbsent(preset.game, () => []).add(preset);
    }
    final sortedKeys = grouped.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final Map<String, List<JudgmentPreset>> sorted = {};
    for (final key in sortedKeys) {
      // Catalog order groups note types/modes and keeps higher grades first.
      // Alphabetical sorting would select BAD before PERFECT by default.
      sorted[key] = grouped[key]!;
    }
    return sorted;
  }

  JudgmentPreset? findJudgmentPresetById(String? id) {
    if (id == null) return null;
    for (final preset in allJudgmentPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return null;
  }

  // カスタムノートと設定を保存
  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // カスタムノートの保存
    final List<String> customNoteNames = customNotes
        .map((note) => note.name)
        .toList();
    final List<String> customNoteValues = customNotes
        .map((note) => note.note.toString())
        .toList();
    final List<String> customNoteDotted = customNotes
        .map((note) => note.dotted.toString())
        .toList();

    prefs.setStringList('customNoteNames', customNoteNames);
    prefs.setStringList('customNoteValues', customNoteValues);
    prefs.setStringList('customNoteDotted', customNoteDotted);

    // 音符の状態を保存
    final List<String> noteKeys = enabledNotes.keys.toList();
    final List<String> noteValues = enabledNotes.values
        .map((e) => e.toString())
        .toList();

    prefs.setStringList('enabledNotesKeys', noteKeys);
    prefs.setStringList('enabledNotesValues', noteValues);

    // 時間単位の保存
    prefs.setString('selectedUnit', selectedUnit);
    prefs.setString('selectedTimeScale', selectedTimeScale);

    //小数の桁数の保存
    prefs.setInt('numDecimal', numDecimal);

    //+-ボタンの増減値
    prefs.setDouble('deltaValue', deltaValue);

    //Material You
    prefs.setBool('useMaterialYou', useMaterialYou);

    // 判定プリセット
    prefs.setStringList(
      'customJudgmentPresets',
      customJudgmentPresets
          .map((preset) => jsonEncode(preset.toJson()))
          .toList(),
    );
    prefs.setStringList(
      'hiddenJudgmentPresetIds',
      hiddenJudgmentPresetIds.toList(),
    );
  }

  // SharedPreferencesから設定を読み込む
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // カスタムノートの読み込み
    final List<String>? customNoteNames = prefs.getStringList(
      'customNoteNames',
    );
    final List<String>? customNoteValues = prefs.getStringList(
      'customNoteValues',
    );
    final List<String>? customNoteDotted = prefs.getStringList(
      'customNoteDotted',
    );

    final keys = prefs.getStringList('enabledNotesKeys') ?? [];
    final values = prefs.getStringList('enabledNotesValues') ?? [];
    final visibility = {
      for (var i = 0; i < keys.length && i < values.length; i++)
        keys[i]: values[i] == 'true',
    };
    enabledNotes = {
      for (final note in notes) note.name: visibility[note.name] ?? true,
    };
    customNotes = [];
    if (customNoteNames != null && customNoteValues != null) {
      for (
        var i = 0;
        i < customNoteNames.length && i < customNoteValues.length;
        i++
      ) {
        final value = double.tryParse(customNoteValues[i]);
        final original = customNoteNames[i];
        if (original.trim().isEmpty ||
            value == null ||
            !value.isFinite ||
            value <= 0) {
          continue;
        }
        final name = _uniqueName(original.trim());
        final dotted =
            customNoteDotted != null &&
            i < customNoteDotted.length &&
            customNoteDotted[i] == 'true';
        customNotes.add(NoteData(name, value, dotted));
        enabledNotes[name] = visibility[original] ?? true;
      }
    }

    // 時間単位を読み込む
    selectedUnit = prefs.getString('selectedUnit') ?? 'auto';

    selectedTimeScale = prefs.getString('selectedTimeScale') ?? '1s';

    //小数の桁数を読み込む
    numDecimal = (prefs.getInt('numDecimal') ?? 2).clamp(0, maxDecimals);

    //+-ボタンの増減値
    final step = prefs.getDouble('deltaValue') ?? 1.0;
    deltaValue = step.isFinite && step > 0 ? step : 1;

    //Material You
    if (isDynamicColorAvailable) {
      useMaterialYou = prefs.getBool('useMaterialYou') ?? true;
    } else {
      useMaterialYou = prefs.getBool('useMaterialYou') ?? false;
    }

    final List<String>? presetJson = prefs.getStringList(
      'customJudgmentPresets',
    );
    customJudgmentPresets = [];
    if (presetJson != null) {
      customJudgmentPresets = presetJson
          .map(
            (entry) => JudgmentPreset.fromJson(
              jsonDecode(entry) as Map<String, dynamic>,
            ),
          )
          .toList();
    }

    hiddenJudgmentPresetIds =
        prefs.getStringList('hiddenJudgmentPresetIds')?.toSet() ?? {};

    notifyListeners();
  }

  // 時間単位の変更
  void setUnit(String unit) {
    selectedUnit = unit;
    _saveSettings(); // 設定を保存
    notifyListeners();
  }

  // 時間単位の変更(2ページ目)
  void setTimeScale(String unit) {
    selectedTimeScale = unit;
    _saveSettings(); // 設定を保存
    notifyListeners();
  }

  // 小数の桁数の変更
  void setNumDecimal(int num) {
    numDecimal = num.clamp(0, maxDecimals);
    _saveSettings(); // 設定を保存
    notifyListeners();
  }

  // +/-ボタンの増減値変更
  void setDeltaValue(double num) {
    if (!num.isFinite || num <= 0) return;
    deltaValue = num;
    _saveSettings(); // 設定を保存
    notifyListeners();
  }

  // Material You変更
  void setMaterialYou(bool isMaterialYou) {
    useMaterialYou = isMaterialYou;
    _saveSettings(); // 設定を保存
    notifyListeners();
  }

  // 音符の有効/無効を切り替え
  void toggleNoteEnabled(String note) {
    enabledNotes[note] = !enabledNotes[note]!;
    _saveSettings(); // 設定を保存
    notifyListeners();
  }

  // 音符の状態を一括変更
  void setEnabledNotes(Map<String, bool> newEnabledNotes) {
    enabledNotes = newEnabledNotes;
    _saveSettings(); // 設定を保存
    notifyListeners();
  }

  // カスタムノートの追加
  void addCustomNote(String name, double value, [bool dotted = false]) {
    if (name.trim().isEmpty || !value.isFinite || value <= 0) return;
    final key = _uniqueName(name.trim());
    customNotes.add(NoteData(key, value, dotted));
    enabledNotes[key] = true;
    _saveSettings(); // 保存
    notifyListeners();
  }

  // カスタムノートの削除
  void removeCustomNote(String noteName) {
    final index = customNotes.indexWhere((note) => note.name == noteName);
    if (index < 0) return;
    customNotes.removeAt(index);
    enabledNotes.remove(noteName);
    _saveSettings(); // 保存
    notifyListeners();
  }

  void addCustomJudgmentPreset({
    required String game,
    required String label,
    required double earlyMs,
    required double lateMs,
  }) {
    final preset = JudgmentPreset.custom(
      game: game.trim(),
      label: label.trim(),
      earlyMs: earlyMs,
      lateMs: lateMs,
    );
    customJudgmentPresets.add(preset);
    hiddenJudgmentPresetIds.remove(preset.id);
    _saveSettings();
    notifyListeners();
  }

  void removeCustomJudgmentPreset(String presetId) {
    customJudgmentPresets.removeWhere(
      (preset) => preset.id == presetId && preset.isCustom,
    );
    hiddenJudgmentPresetIds.remove(presetId);
    _saveSettings();
    notifyListeners();
  }

  void setPresetVisibility(String presetId, bool isVisible) {
    if (isVisible) {
      hiddenJudgmentPresetIds.remove(presetId);
    } else {
      hiddenJudgmentPresetIds.add(presetId);
    }
    _saveSettings();
    notifyListeners();
  }

  bool isPresetHidden(String presetId) {
    return hiddenJudgmentPresetIds.contains(presetId);
  }

  void updateCustomJudgmentPreset({
    required String presetId,
    required String game,
    required String label,
    required double earlyMs,
    required double lateMs,
  }) {
    for (int i = 0; i < customJudgmentPresets.length; i++) {
      if (customJudgmentPresets[i].id == presetId) {
        customJudgmentPresets[i] = customJudgmentPresets[i].copyWith(
          game: game.trim(),
          label: label.trim(),
          earlyMs: earlyMs,
          lateMs: lateMs,
        );
        _saveSettings();
        notifyListeners();
        break;
      }
    }
  }
}
