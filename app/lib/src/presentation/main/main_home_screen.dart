import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:quran_lib/quran_lib.dart';

import '../../app_strings.dart';
import '../../theme/app_colors.dart';
import '../../util/color_utils.dart';
import '../bookmarks/bookmarks_screen.dart';
import '../quran/quran_screen.dart';
import 'main_controller.dart';

/// Settings screen: choose colours and options, then open the Mushaf or the
/// index (the Android `MainHomeScreen`).
class MainHomeScreen extends StatefulWidget {
  const MainHomeScreen({super.key});

  @override
  State<MainHomeScreen> createState() => _MainHomeScreenState();
}

class _MainHomeScreenState extends State<MainHomeScreen> {
  final _controller = MainController();
  late final _pageField = TextEditingController(text: '${_controller.pageToOpen}');

  @override
  void dispose() {
    _controller.dispose();
    _pageField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final c = _controller;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ColorSection(title: s.pageBackgroundColor, choices: c.bgColors, controller: c),
                _ColorSection(title: s.fontColor, choices: c.fontColors, controller: c),
                _SectionTitle(s.suraFrame),
                _ChoiceTiles<QuranSuraFrame>(
                  choices: QuranSuraFrame.values,
                  selected: c.suraFrame,
                  width: 180,
                  height: 44,
                  onSelect: (frame) => c.update(() => c.suraFrame = frame),
                  tile: (frame) => frame.image == null
                      ? _NoFrame(s.noFrame)
                      : Image.asset(frame.image!, fit: BoxFit.fitWidth),
                ),
                if (c.suraFrame != QuranSuraFrame.none)
                  _ColorSection(
                      title: s.suraHeaderColor, choices: c.surahHeaderColors, controller: c),
                _SectionTitle(s.pageBorder),
                _ChoiceTiles<QuranPageBorder>(
                  choices: QuranPageBorder.values,
                  selected: c.pageBorder,
                  width: 64,
                  height: 90,
                  onSelect: (border) => c.update(() => c.pageBorder = border),
                  tile: (border) => border == QuranPageBorder.none
                      ? _NoFrame(s.noFrame)
                      : QuranPageBorderBox(
                          border: border,
                          color: frameColor(c.pageBorderColors.selectedCode),
                          // A small picture needs more of it, to be seen.
                          depth: 0.16,
                          gap: 2,
                          child: const SizedBox.expand(),
                        ),
                ),
                if (c.pageBorder != QuranPageBorder.none)
                  _ColorSection(
                      title: s.pageBorderColor, choices: c.pageBorderColors, controller: c),
                _ColorSection(title: s.suraTitleColor, choices: c.surahTitleColors, controller: c),
                _ColorSection(title: s.ayaNumberColor, choices: c.ayaNumberColors, controller: c),
                _ColorSection(title: s.highlightColor, choices: c.highlightColors, controller: c),
                _ColorSection(
                    title: s.bookmarkHighlightColor,
                    choices: c.bookmarkHighlightColors,
                    controller: c),
                _ColorSection(
                    title: s.errorHighlightColor, choices: c.errorHighlightColors, controller: c),
                _ToggleSection(
                  title: s.highlightWordOrAya,
                  first: (s.highlightAya, c.highlightType == QuranConstants.highlightTypeAya,
                      () => c.update(() => c.highlightType = QuranConstants.highlightTypeAya)),
                  second: (s.highlightWord, c.highlightType == QuranConstants.highlightTypeWord,
                      () => c.update(() => c.highlightType = QuranConstants.highlightTypeWord)),
                ),
                _ToggleSection(
                  title: s.clickOnJuzAndSuraNames,
                  first: (s.juzClickable, c.isEnableJuzClick,
                      () => c.update(() => c.isEnableJuzClick = !c.isEnableJuzClick)),
                  second: (s.suraClickable, c.isEnableSuraClick,
                      () => c.update(() => c.isEnableSuraClick = !c.isEnableSuraClick)),
                ),
                _ToggleSection(
                  title: s.fontWeight,
                  first: (s.bold, c.isBoldFont, () => c.update(() => c.isBoldFont = true)),
                  second: (s.regular, !c.isBoldFont, () => c.update(() => c.isBoldFont = false)),
                ),
                _SectionTitle(s.quranPagesVersion),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final version in MainController.versions)
                      ChoiceChip(
                        label: Text(s.mushaf(version)),
                        selected: c.quranPagesVersion == version,
                        showCheckmark: false,
                        selectedColor: AppColors.colorPrimary,
                        labelStyle: TextStyle(
                          fontSize: 13,
                          color: c.quranPagesVersion == version
                              ? AppColors.white
                              : AppColors.colorPrimary,
                        ),
                        onSelected: (_) => c.update(() => c.quranPagesVersion = version),
                      ),
                  ],
                ),
                _SectionTitle(s.pageNumber),
                TextField(
                  controller: _pageField,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(color: AppColors.colorPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.all(10),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppColors.gray200),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppColors.colorPrimary),
                    ),
                  ),
                  onChanged: (v) => c.pageToOpen = int.tryParse(v) ?? 1,
                ),
                const SizedBox(height: 20),
                _BigButton(
                  label: s.openQuranPage,
                  filled: true,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => QuranScreen(config: c.buildConfig()),
                  )),
                ),
                const SizedBox(height: 12),
                _BigButton(
                  label: s.openQuranIndex,
                  filled: false,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => BookmarksScreen(config: c.buildConfig()),
                  )),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 5),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14, color: AppColors.colorPrimary, fontWeight: FontWeight.w600)),
      );
}

class _ColorSection extends StatelessWidget {
  const _ColorSection({required this.title, required this.choices, required this.controller});

  final String title;
  final ColorChoices choices;
  final MainController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: choices.codes.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final selected = choices.selected == i;
              return GestureDetector(
                onTap: () => controller.select(choices, i),
                child: Container(
                  width: 40,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      width: selected ? 2 : 1,
                      color: selected ? AppColors.colorPrimary : AppColors.gray200,
                    ),
                  ),
                  child: choices.codes[i] == ownColors
                      ? Center(
                          child: Text(AppStrings.of(context).ownColors,
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.colorPrimary)),
                        )
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            color: parseHexColor(choices.codes[i]),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// A row of pictures to choose one of.
class _ChoiceTiles<T> extends StatelessWidget {
  const _ChoiceTiles({
    required this.choices,
    required this.selected,
    required this.width,
    required this.height,
    required this.onSelect,
    required this.tile,
  });

  final List<T> choices;
  final T selected;
  final double width;
  final double height;
  final ValueChanged<T> onSelect;
  final Widget Function(T choice) tile;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height + 12,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: choices.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final choice = choices[i];
          final isSelected = choice == selected;
          return GestureDetector(
            onTap: () => onSelect(choice),
            child: Container(
              width: width + 12,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  width: isSelected ? 2 : 1,
                  color: isSelected ? AppColors.colorPrimary : AppColors.gray200,
                ),
              ),
              child: Center(child: tile(choice)),
            ),
          );
        },
      ),
    );
  }
}

class _NoFrame extends StatelessWidget {
  const _NoFrame(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(label,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12, color: AppColors.colorPrimary));
}

typedef _Toggle = (String label, bool selected, VoidCallback onTap);

class _ToggleSection extends StatelessWidget {
  const _ToggleSection({required this.title, required this.first, required this.second});

  final String title;
  final _Toggle first;
  final _Toggle second;

  @override
  Widget build(BuildContext context) {
    Widget toggle(_Toggle t) => Expanded(
          child: GestureDetector(
            onTap: t.$3,
            child: Container(
              padding: const EdgeInsets.all(4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.$2 ? AppColors.colorPrimary : AppColors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: t.$2 ? AppColors.colorPrimary : AppColors.gray200),
              ),
              child: Text(
                t.$1,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: t.$2 ? AppColors.white : AppColors.colorPrimary,
                ),
              ),
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title),
        Row(children: [toggle(first), const SizedBox(width: 10), toggle(second)]),
      ],
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.label, required this.filled, required this.onTap});

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: filled ? AppColors.colorPrimary : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: filled ? BorderSide.none : const BorderSide(color: AppColors.colorPrimary, width: 2),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          height: 50,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: filled ? AppColors.white : AppColors.colorPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
