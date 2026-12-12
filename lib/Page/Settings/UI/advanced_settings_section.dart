import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:musical_note_calculator/l10n/app_localizations.dart';

import '../../../ParamData/settings_model.dart';
import '../../../UI/numeric_input_column.dart';
import 'settings_section_card.dart';

class AdvancedSettingsSection extends StatefulWidget {
  const AdvancedSettingsSection({super.key});

  @override
  State<AdvancedSettingsSection> createState() =>
      _AdvancedSettingsSectionState();
}

class _AdvancedSettingsSectionState extends State<AdvancedSettingsSection> {
  late TextEditingController decimalsController;
  final FocusNode decimalsFocusNode = FocusNode();

  late TextEditingController deltaValueController;
  final FocusNode deltaValueFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    final settingsModel = context.read<SettingsModel>();
    decimalsController = TextEditingController(
      text: settingsModel.numDecimal.toString(),
    );
    deltaValueController = TextEditingController(
      text: settingsModel.deltaValue.toString(),
    );
    decimalsFocusNode.addListener(() {
      if (!decimalsFocusNode.hasFocus) {
        decimalsController.text = settingsModel.numDecimal.toString();
      }
    });
    deltaValueFocusNode.addListener(() {
      if (!deltaValueFocusNode.hasFocus) {
        deltaValueController.text = settingsModel.deltaValue.toString();
      }
    });
  }

  @override
  void dispose() {
    decimalsController.dispose();
    decimalsFocusNode.dispose();
    deltaValueController.dispose();
    deltaValueFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final settings = context.read<SettingsModel>();
    void changeDecimals(int value) {
      settings.setNumDecimal(value);
      decimalsController.text = settings.numDecimal.toString();
    }

    void changeStep(double value) {
      settings.setDeltaValue(value);
      deltaValueController.text = settings.deltaValue.toString();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 小数桁数セクション
        SettingsSectionCard(
          title: loc.decimal_places,
          child: NumericInputColumnWidget(
            controller: decimalsController,
            focusNode: decimalsFocusNode,
            titleText: '',
            onChanged: (text) {
              if (text.isEmpty) return;
              final value = int.tryParse(text);
              if (value == null ||
                  value < 0 ||
                  value > SettingsModel.maxDecimals) {
                changeDecimals(value ?? settings.numDecimal);
              } else {
                settings.setNumDecimal(value);
              }
            },
            onIncrement: () => changeDecimals(settings.numDecimal + 1),
            onDecrement: () => changeDecimals(settings.numDecimal - 1),
          ),
        ),
        // 増減値セクション
        SettingsSectionCard(
          title: loc.deltaValue,
          child: NumericInputColumnWidget(
            controller: deltaValueController,
            focusNode: deltaValueFocusNode,
            titleText: '',
            decimal: true,
            onChanged: (text) {
              final value = double.tryParse(text);
              if (value != null) settings.setDeltaValue(value);
            },
            onIncrement: () => changeStep(settings.deltaValue + 1),
            onDecrement: () => changeStep(settings.deltaValue - 1),
          ),
        ),
      ],
    );
  }
}
