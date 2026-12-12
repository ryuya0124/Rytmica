import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:musical_note_calculator/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../ParamData/settings_model.dart';
import '../Metronome/metronome_page.dart';
import 'UI/unit_switch_section.dart';
import 'UI/notes_list.dart';
import '../../UI/adaptive_layout.dart';
import '../../UI/page_intro_banner.dart';

class HomePage extends StatefulWidget {
  final TextEditingController bpmController; // bpmControllerを保持
  final FocusNode bpmFocusNode; // bpmFocusNodeを保持
  final void Function(double bpm, String note, String interval)?
  onMetronomeRequest;

  const HomePage({
    super.key,
    required this.bpmController,
    required this.bpmFocusNode,
    this.onMetronomeRequest,
  });
  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late TextEditingController bpmController;
  late FocusNode bpmFocusNode;
  late StreamController<List<Map<String, String>>> _notesStreamController;
  List<String> units = ['auto', 's', 'ms', 'µs'];

  @override
  void initState() {
    super.initState();
    bpmController = widget.bpmController;
    bpmFocusNode = widget.bpmFocusNode;

    bpmController.addListener(_calculateNotes);
    _notesStreamController =
        StreamController<List<Map<String, String>>>.broadcast();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _calculateNotes();
    });
  }

  @override
  void dispose() {
    bpmController.removeListener(_calculateNotes); // リスナーを解除
    _notesStreamController.close(); // StreamControllerを閉じる
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // final appBarColor = Theme.of(context).primaryColor; // Unused
    final enabledNotes = context.watch<SettingsModel>().enabledNotes;
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1240),
                  child: PageIntroBanner(
                    icon: Icons.timer_outlined,
                    title: AppLocalizations.of(context)!.note_spacing,
                    subtitle: AppLocalizations.of(context)!.homePageSubtitle,
                  ),
                ),
              ),
            ),
            UnitSwitchSection(
              selectedUnit: context.watch<SettingsModel>().selectedUnit,
              units: units,
              onChanged: context.read<SettingsModel>().setUnit,
            ),
            NotesList(
              notesStream: _notesStreamController.stream,
              enabledNotes: enabledNotes,
              onNoteTap: (note) {
                final bpm = double.tryParse(bpmController.text) ?? 120.0;
                final supportsInlinePanel = AdaptiveLayoutInfo.of(context)
                    .supportsInlinePanel;

                if (supportsInlinePanel && widget.onMetronomeRequest != null) {
                  widget.onMetronomeRequest!(
                    bpm,
                    note['name']!,
                    note['duration']!,
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MetronomePage(
                        bpm: bpm,
                        note: note['name']!,
                        interval: note['duration']!,
                      ),
                    ),
                  ).then((result) {
                    if (!mounted) return;
                    if (result != null &&
                        result is Map &&
                        result['switchToSplit'] == true) {
                      if (widget.onMetronomeRequest != null) {
                        widget.onMetronomeRequest!(
                          bpm,
                          note['name']!,
                          note['duration']!,
                        );
                      }
                    }
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _calculateNotes() {
    final bpmInput = bpmController.text;
    if (bpmInput.isEmpty) {
      _notesStreamController.add([]);
      return;
    }

    final bpm = double.tryParse(bpmInput);
    if (bpm == null || !bpm.isFinite || bpm <= 0) {
      _notesStreamController.add([]);
      return;
    }

    final settings = context.read<SettingsModel>();
    final notesList = settings.allNotes
        .map(
          (note) => {
            'name': note.name,
            'duration': settings.formatNoteDuration(bpm, note),
          },
        )
        .toList();

    _notesStreamController.add(notesList);
  }
}
