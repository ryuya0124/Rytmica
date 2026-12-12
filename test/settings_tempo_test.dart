import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musical_note_calculator/main.dart';
import 'package:musical_note_calculator/UI/modern_side_bar.dart';
import 'package:musical_note_calculator/Page/Metronome/metronome_content.dart';
import 'package:musical_note_calculator/Page/Settings/UI/advanced_settings_section.dart';
import 'package:musical_note_calculator/Page/Home/UI/note_card.dart';
import 'package:musical_note_calculator/ParamData/settings_model.dart';
import 'package:musical_note_calculator/ParamData/notes.dart';
import 'package:musical_note_calculator/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SettingsModel settings;
  final calls = <MethodCall>[];
  setUp(() {
    settings = SettingsModel();
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    for (final name in ['metronome', 'metronome_tick']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (call) async {
            calls.add(call);
            return null;
          });
    }
  });
  Future<void> open(WidgetTester tester, String bpm) async {
    await tester.binding.setSurfaceSize(const Size(1200, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: settings, child: const MyApp()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, bpm);
    await tester.pumpAndSettle();
  }

  testWidgets('decimal precision stays in range after reopening settings', (
    tester,
  ) async {
    Widget panel(SettingsModel model) => ChangeNotifierProvider.value(
      value: model,
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AdvancedSettingsSection()),
      ),
    );
    await tester.pumpWidget(panel(settings));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '21');
    await tester.pumpAndSettle();
    final restored = SettingsModel();
    await restored.initialize();
    expect(restored.numDecimal, 20);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(panel(restored));
    final exception = tester.takeException();
    expect(exception, isNull);
  });
  test('edit and reload custom preset', () async {
    settings.addCustomJudgmentPreset(
      game: 'Old',
      label: 'Perfect',
      earlyMs: 35,
      lateMs: 35,
    );
    final id = settings.customJudgmentPresets.single.id;
    settings.updateCustomJudgmentPreset(
      presetId: id,
      game: 'New',
      label: 'Great',
      earlyMs: 45,
      lateMs: 46,
    );
    await Future<void>.delayed(Duration.zero);
    final restored = SettingsModel();
    await restored.initialize();
    final item = restored.customJudgmentPresets.single;
    expect(item.game, 'New');
    expect(item.id, id);
    expect(item.earlyMs, 45);
    expect(item.lateMs, 46);
    expect(item.label, 'Great');
  });
  testWidgets('metronome panel, decimal playback and live changes', (
    tester,
  ) async {
    await open(tester, '120.5');
    await tester.tap(find.byKey(const ValueKey('metronome-toggle')));
    await tester.pumpAndSettle();
    final panel = find.byType(MetronomeContent);
    final state = tester.state<MetronomeContentState>(panel);
    state.startMetronome();
    await tester.pump();
    final audio = calls
        .lastWhere((call) => call.method == 'setBPM')
        .arguments['bpm'];
    expect(audio, 120.5);
    expect(
      calls.firstWhere((call) => call.method == 'init').arguments['bpm'],
      120.5,
    );
    expect(
      calls.map((call) => call.method),
      containsAllInOrder(['init', 'setBPM', 'setTimeSignature', 'play']),
    );
    expect(state.intervalTime, '497.93 ms');
    await tester.enterText(find.byType(TextField).first, '180');
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.widget.bpm, 180);
    expect(state.intervalTime, '333.33 ms');
    expect(
      calls.lastWhere((call) => call.method == 'setBPM').arguments['bpm'],
      180.0,
    );
    settings.setUnit('s');
    await tester.pump();
    expect(state.intervalTime, '0.33 s');
    state.stopMetronome();
    await tester.pumpAndSettle();
  });
  testWidgets('change decimal count without editing BPM', (tester) async {
    await open(tester, '120');
    String first() =>
        tester.widget<NoteCard>(find.byType(NoteCard).first).note['duration']!;
    final before = first();
    settings.setNumDecimal(1);
    await tester.pumpAndSettle();
    final after = first();
    await tester.enterText(find.byType(TextField).first, '120.0');
    await tester.pumpAndSettle();
    expect(after, isNot(before));
    expect(first(), after);
  });
  test('same name custom notes can be removed independently', () {
    settings.addCustomNote('sample', 7);
    settings.addCustomNote('sample', 9);
    settings.removeCustomNote('sample');
    expect(settings.customNotes.single.note, 9);
    expect(settings.enabledNotes['sample (2)'], true);
    expect(notes.where((note) => note.name == 'sample'), isEmpty);
  });
  testWidgets('settings page time unit is applied on return to home', (
    tester,
  ) async {
    await open(tester, '120');
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ms'));
    await tester.pumpAndSettle();
    expect(settings.selectedUnit, 'ms');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NoteCard>(find.byType(NoteCard).first).note['duration'],
      '16000.00 ms',
    );
    await tester.enterText(find.byType(TextField).first, '240');
    await tester.pumpAndSettle();
    final selection = tester
        .widget<SegmentedButton<String>>(
          find.byType(SegmentedButton<String>).first,
        )
        .selected;
    final first = tester
        .widget<NoteCard>(find.byType(NoteCard).first)
        .note['duration'];
    expect(selection, {'ms'});
    expect(first, '8000.00 ms');
  });
  testWidgets('decrementing a fractional step keeps it positive', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: AdvancedSettingsSection()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '0.5');
    await tester.tap(find.byIcon(Icons.remove).last);
    await tester.pumpAndSettle();
    final restored = SettingsModel();
    await restored.initialize();
    expect(restored.deltaValue, 0.5);
  });

  test(
    'legacy settings preserve duplicate and built-in notes on reload',
    () async {
      SharedPreferences.setMockInitialValues({
        'customNoteNames': <String>['quarter_note', 'extra', 'extra'],
        'customNoteValues': <String>['5', '7', '9'],
        'customNoteDotted': <String>['false', 'true', 'false'],
        'enabledNotesKeys': <String>['extra'],
        'enabledNotesValues': <String>['false'],
        'numDecimal': 999,
        'deltaValue': -0.5,
      });
      await settings.initialize();
      expect(settings.numDecimal, 20);
      expect(settings.deltaValue, 1);
      expect(settings.findNoteData('quarter_note').note, 4);
      expect(settings.findNoteData('quarter_note (2)').note, 5);
      expect(settings.enabledNotes['extra (2)'], false);
      settings.removeCustomNote('quarter_note');
      settings.removeCustomNote('extra');
      await Future<void>.delayed(Duration.zero);
      await settings.initialize();
      expect(settings.allNotes.length, notes.length + 2);
      expect(settings.enabledNotes['quarter_note'], true);
      expect(settings.findNoteData('extra (2)').note, 9);
      expect(settings.enabledNotes['extra (2)'], false);
    },
  );

  testWidgets('fractional step works with zero decimal display precision', (
    tester,
  ) async {
    settings.setNumDecimal(0);
    settings.setDeltaValue(0.5);
    await open(tester, '120');
    await tester.tap(find.byIcon(Icons.add_rounded).first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '120.5',
    );
  });

  testWidgets(
    'invalid tempos do not reach the player and valid input restores it',
    (tester) async {
      await open(tester, '120');
      await tester.tap(find.byKey(const ValueKey('metronome-toggle')));
      await tester.pumpAndSettle();
      final state = tester.state<MetronomeContentState>(
        find.byType(MetronomeContent),
      );
      state.startMetronome();
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, '0.00001');
      await tester.pumpAndSettle();
      expect(state.isPlaying, isFalse);
      expect(
        calls.where((call) => call.method == 'setBPM').last.arguments['bpm'],
        120,
      );
      await tester.enterText(find.byType(TextField).first, '0.75');
      await tester.pumpAndSettle();
      state.startMetronome();
      await tester.pump();
      expect(state.isPlaying, isTrue);
      expect(
        calls.where((call) => call.method == 'setBPM').last.arguments['bpm'],
        0.75,
      );
      state.stopMetronome();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'adding and removing a custom note refreshes cards and the open panel',
    (tester) async {
      await open(tester, '120');
      for (final note in notes) {
        settings.toggleNoteEnabled(note.name);
      }
      settings.addCustomNote('extra', 7, true);
      await tester.pumpAndSettle();
      final card = find.byType(NoteCard);
      expect(tester.widget<NoteCard>(card).note['duration'], '428.57 ms');
      await tester.tap(card);
      await tester.pumpAndSettle();
      final state = tester.state<MetronomeContentState>(
        find.byType(MetronomeContent),
      );
      expect(state.note, 'extra');
      state.startMetronome();
      await tester.pump();
      expect(
        calls.lastWhere((call) => call.method == 'setBPM').arguments['bpm'],
        140,
      );
      settings.removeCustomNote('extra');
      await tester.pump(const Duration(milliseconds: 300));
      expect(state.note, 'quarter_note');
      expect(state.intervalTime, '500.00 ms');
      expect(
        calls.lastWhere((call) => call.method == 'setBPM').arguments['bpm'],
        120,
      );
      state.stopMetronome();
      await tester.pumpAndSettle();
      expect(card, findsNothing);
    },
  );

  testWidgets(
    'time scale and precision refresh note count and BPM conversion',
    (tester) async {
      for (final note in notes.where((n) => n.name != 'quarter_note')) {
        settings.toggleNoteEnabled(note.name);
      }
      await open(tester, '120');
      Future<void> select(int index) async {
        tester
            .widget<ModernSideBar>(find.byType(ModernSideBar))
            .onDestinationSelected(index);
        await tester.pumpAndSettle();
      }

      await select(1);
      final loc = AppLocalizations.of(
        tester.element(find.byType(ModernSideBar)),
      )!;
      expect(find.text(loc.noteCountValue('2.00')), findsOneWidget);
      settings.setTimeScale('100ms');
      settings.setNumDecimal(3);
      await tester.pumpAndSettle();
      expect(find.text(loc.noteCountValue('0.200')), findsOneWidget);
      expect(
        tester
            .widget<SegmentedButton<String>>(
              find.byType(SegmentedButton<String>),
            )
            .selected,
        {'100ms'},
      );
      await select(2);
      await tester.tap(find.byType(ExpansionTile));
      await tester.pumpAndSettle();
      expect(find.text('BPM: 120.000'), findsOneWidget);
      settings.setNumDecimal(1);
      await tester.pumpAndSettle();
      expect(find.text('BPM: 120.0'), findsOneWidget);
    },
  );

  testWidgets('max precision fits compact metronome', (tester) async {
    settings.setNumDecimal(20);
    await open(tester, '120.5');
    await tester.tap(find.byKey(const ValueKey('metronome-toggle')));
    await tester.pumpAndSettle();
    await tester.binding.setSurfaceSize(const Size(320, 700));
    await tester.pumpAndSettle();
    expect(find.byType(MetronomeContent), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
