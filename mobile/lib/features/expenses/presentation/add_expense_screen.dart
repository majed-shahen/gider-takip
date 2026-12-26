import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/models/expense.dart';
import '../../../core/models/expense_category.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/widgets/amount_input_card.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/labeled_section.dart';
import '../../../core/widgets/large_amount_dialog.dart';
import '../../../core/widgets/owner_toggle.dart';
import '../../../core/widgets/save_button.dart';
import '../../../core/widgets/segmented_toggle.dart';
import '../../auth/providers/auth_provider.dart';
import '../../budget/data/budget_progress.dart';
import '../../budget/providers/budget_providers.dart';
import '../../groups/data/equal_split.dart';
import '../../groups/data/group.dart';
import '../../groups/data/groups_repository.dart';
import '../../groups/presentation/widgets/group_picker.dart';
import '../../groups/presentation/widgets/member_picker.dart';
import '../../groups/providers/groups_providers.dart';
import '../providers/expenses_provider.dart';
import 'widgets/entry_mode_tabs.dart';
import '../../categories/presentation/widgets/category_picker.dart';
import '../../../core/l10n/l10n.dart';

/// Gider Ekle — docs/design/screens/AddExpense.dc.html
///
/// With [groupId] (opened from a group's "Ortak gider ekle") the form starts
/// on "Ortak ev" with that group chosen.
///
/// With [editExpenseId] it is "Gideri düzenle" (Düzenle on a personal manual
/// or bank expense): the form starts with the expense's amount, category,
/// title and date; the tabs and "Bu gider kime ait?" are hidden.
class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key, this.groupId, this.editExpenseId});

  final String? groupId;
  final String? editExpenseId;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen>
    with RestorationMixin {
  /// The expense being edited (found in the loaded list), or null.
  late final Expense? _editing = widget.editExpenseId == null
      ? null
      : ref
            .read(loadedExpensesProvider)
            .where((e) => e.id == widget.editExpenseId)
            .firstOrNull;

  bool get _isEdit => widget.editExpenseId != null;

  late int _amountKurus = _editing?.amountKurus ?? 0;
  late ExpenseCategory? _category = _editing?.category;
  late DateTime _date = _editing == null ? _today() : _dayOf(_editing.date);

  /// Edit mode keeps the original time unless another day is picked.
  bool _dateChanged = false;
  bool _saving = false;
  String? _error;

  late ExpenseOwner _owner = widget.groupId == null
      ? ExpenseOwner.me
      : ExpenseOwner.shared;

  /// The group picked for a shared expense (see [_sharedGroup]).
  late String? _groupId = widget.groupId;

  /// "Kişiye özel" (task 38): split only between [_people] (user ids of
  /// the group's current members), instead of "Eşit böl" between everyone.
  bool _custom = false;
  final Set<String> _people = {};

  late final _noteController = TextEditingController(text: _editing?.title);
  late final _dateController = TextEditingController(text: formatDate(_date));

  /// My groups, or none while they load / after an error. (Read here; the
  /// build watches myGroupsProvider in [_buildOwner].)
  List<GroupDetails> get _groups =>
      ref.read(myGroupsProvider).value ?? const [];

  /// The group a shared expense goes to: the picked one, or the only one.
  /// Null when the expense is personal or no group is picked yet.
  GroupDetails? get _sharedGroup =>
      _owner == ExpenseOwner.shared ? chosenGroup(_groups, _groupId) : null;

  bool get _isShared => _owner == ExpenseOwner.shared && _groups.isNotEmpty;

  bool get _canSave =>
      _amountKurus > 0 &&
      _category != null &&
      (_isEdit || !_isShared || (_sharedGroup != null && _peopleOk));

  /// "Kişiye özel" needs someone besides me (only me = "Sadece bana").
  bool get _peopleOk => !_custom || _people.any((id) => id != _me);

  String? get _me => ref.read(authProvider)?.id;

  /// The people to split between, or null for everyone (Eşit böl, or every
  /// member picked).
  List<String>? _peopleFor(GroupDetails group) {
    if (!_custom) return null;
    final members = [for (final m in group.currentMembers) m.userId];
    final picked = [
      for (final id in members)
        if (_people.contains(id)) id,
    ];
    return picked.length == members.length ? null : picked;
  }

  static DateTime _today() => _dayOf(DateTime.now());

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  // --- Draft kept when Android kills the app in the background (task 49) ---

  /// The form as JSON, saved by Android with the screen.
  final _draft = RestorableStringN(null);

  @override
  String get restorationId => 'add-expense';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_draft, 'draft');
    final saved = _draft.value;
    if (saved != null) _applyDraft(jsonDecode(saved) as Map<String, dynamic>);
    _noteController.addListener(_saveDraft);
  }

  /// Every change of the form goes through setState (the note through its
  /// listener), so the saved draft is always the form on screen.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _saveDraft();
  }

  void _saveDraft() {
    final category = _category;
    _draft.value = jsonEncode({
      'amount': _amountKurus,
      'category': category == null
          ? null
          : category.isCustom
          ? {
              'id': category.id,
              'name': category.label,
              'icon': category.iconName,
              'color': category.colorName,
            }
          : {'key': category.key},
      'date': _date.toIso8601String(),
      'dateChanged': _dateChanged,
      'owner': _owner.name,
      'groupId': _groupId,
      'custom': _custom,
      'people': _people.toList(),
      'note': _noteController.text,
    });
  }

  void _applyDraft(Map<String, dynamic> draft) {
    final category = draft['category'] as Map<String, dynamic>?;
    _amountKurus = draft['amount'] as int;
    _category = category == null ? null : ExpenseCategory.fromRow(category);
    _date = DateTime.parse(draft['date'] as String);
    _dateChanged = draft['dateChanged'] as bool;
    _owner = ExpenseOwner.values.byName(draft['owner'] as String);
    _groupId = draft['groupId'] as String?;
    _custom = draft['custom'] as bool;
    _people
      ..clear()
      ..addAll((draft['people'] as List).cast<String>());
    _noteController.text = draft['note'] as String;
    _dateController.text = formatDate(_date);
  }

  @override
  void dispose() {
    _draft.dispose();
    _noteController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  Future<void> _pickDate() async {
    final today = _today();
    final twoYearsAgo = DateTime(today.year - 2, today.month, today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      // An older expense being edited keeps its own day pickable.
      firstDate: _date.isBefore(twoYearsAgo) ? _date : twoYearsAgo,
      lastDate: _date.isAfter(today) ? _date : today,
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateChanged = true;
      _dateController.text = formatDate(picked);
    });
  }

  /// Saves to public.expenses; the form closes only once it's saved.
  Future<void> _save() async {
    if (_saving) return;
    if (!await confirmLargeAmount(context, _amountKurus) || !mounted) return;
    final editing = _editing;
    if (editing != null) return _saveEdit(editing);
    final category = _category!;
    final note = _noteController.text.trim();

    setState(() {
      _saving = true;
      _error = null;
    });
    // The limits must be loaded before "before" is taken: with an empty list
    // a category that was already over its limit would look newly crossed.
    try {
      await ref.read(budgetLimitsProvider.future);
    } catch (_) {
      // Limits couldn't load: no warning this time, the save still runs.
    }
    if (!mounted) return;
    final before = budgetFor(ref.read(budgetProgressProvider), category);
    final group = _isShared ? _sharedGroup : null;

    final expense = Expense(
      id: '', // given by the database
      title: note.isNotEmpty ? note : category.label,
      amountKurus: _amountKurus,
      category: category,
      date: _date,
      owner: group == null ? ExpenseOwner.me : ExpenseOwner.shared,
      source: ExpenseSource.manual,
      note: note.isNotEmpty ? note : null,
      groupId: group?.group.id,
    );
    final notifier = ref.read(expensesProvider.notifier);
    try {
      if (group == null) {
        await notifier.add(expense);
      } else {
        await notifier.addGroupExpense(
          group.group.id,
          expense,
          people: _peopleFor(group),
        );
      }
    } catch (error) {
      // Logged by the repository; the form stays so nothing is lost. Shown
      // above the button (a SnackBar would cover it and block a retry).
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = groupErrorCode(error) == 'not_a_member'
            ? context.l10n.groupNotMember
            : saveErrorMessageFor(error);
      });
      return;
    }
    if (!mounted) return;
    // The group's balances and "Kim ne kadar ödedi?" changed.
    if (group != null) ref.invalidate(myGroupsProvider);

    // Warn when this expense pushed its category to 80 % or over the limit.
    // The app-wide ScaffoldMessenger keeps the SnackBar visible on Home.
    final after = budgetFor(ref.read(budgetProgressProvider), category);
    final message = limitCrossedMessage(before, after);
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
    _close();
  }

  /// Düzenle: saves the changed fields of [editing].
  Future<void> _saveEdit(Expense editing) async {
    final category = _category!;
    final text = _noteController.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    final before = budgetFor(ref.read(budgetProgressProvider), category);
    final updated = editing.copyWith(
      title: text.isNotEmpty ? text : category.label,
      amountKurus: _amountKurus,
      category: category,
      date: _dateChanged ? _date : editing.date,
      // A manual expense's title is its note (like Gider Ekle); a bank
      // expense keeps its own note.
      note: editing.source == ExpenseSource.manual
          ? (text.isNotEmpty ? text : null)
          : editing.note,
    );
    try {
      await ref.read(expensesProvider.notifier).edit(updated);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = saveErrorMessageFor(error);
      });
      return;
    }
    if (!mounted) return;
    final after = budgetFor(ref.read(budgetProgressProvider), category);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            limitCrossedMessage(before, after) ?? context.l10n.expenseUpdated,
          ),
        ),
      );
    _close();
  }

  @override
  Widget build(BuildContext context) {
    if (_isEdit && _editing == null) return _buildMissing();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPaddingH,
                  AppSpacing.screenPaddingTop,
                  AppSpacing.screenPaddingH,
                  AppSpacing.sectionGap,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: AppSpacing.sectionGap),
                    if (!_isEdit) ...[
                      EntryModeTabs(
                        // Replace this form so Back returns to the tab the
                        // user came from.
                        onScan: () => context.pushReplacement(AppRoutes.scan),
                        onBills: () => context.pushReplacement(AppRoutes.bills),
                      ),
                      const SizedBox(height: AppSpacing.sectionGap),
                    ],
                    AmountInputCard(
                      initialKurus: _amountKurus,
                      onChanged: (kurus) =>
                          setState(() => _amountKurus = kurus),
                    ),
                    const SizedBox(height: AppSpacing.sectionGap),
                    _buildCategories(),
                    const SizedBox(height: AppSpacing.sectionGap),
                    _buildDateAndNote(),
                    if (!_isEdit) ...[
                      const SizedBox(height: AppSpacing.sectionGap),
                      _buildOwner(),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPaddingH,
                0,
                AppSpacing.screenPaddingH,
                AppSpacing.screenPaddingBottom,
              ),
              child: SaveButton(
                onPressed: _canSave ? _save : null,
                saving: _saving,
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Düzenle on an expense that is no longer in the list (e.g. deleted on
  /// another phone).
  Widget _buildMissing() {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingTop,
            AppSpacing.screenPaddingH,
            AppSpacing.screenPaddingBottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: AppSpacing.sectionGap),
              Text(context.l10n.expenseNotFound, style: AppTextStyles.body),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        AppIconButton(
          icon: Icons.close,
          semanticLabel: context.l10n.commonClose,
          onTap: _close,
        ),
        Expanded(
          child: Text(
            _isEdit
                ? context.l10n.expenseEditTitle
                : context.l10n.navAddExpense,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
        ),
        // Same width as the close button so the title stays centered.
        const SizedBox(width: AppSpacing.minTouch),
      ],
    );
  }

  Widget _buildCategories() {
    return LabeledSection(
      label: context.l10n.commonCategory,
      child: CategoryPicker(
        // An edited expense's category even if Gider Ekle doesn't offer it
        // (e.g. a bank expense under Fatura).
        choices: [
          if (_editing != null &&
              !ExpenseCategory.manualEntryChoices.contains(_editing.category))
            _editing.category,
          ...ExpenseCategory.manualEntryChoices,
        ],
        selected: _category,
        // Tapping the selected chip again clears it.
        onSelected: (category) =>
            setState(() => _category = category == _category ? null : category),
      ),
    );
  }

  Widget _buildDateAndNote() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: LabeledSection(
            label: context.l10n.commonDate,
            gap: 6,
            child: TextField(
              controller: _dateController,
              readOnly: true,
              onTap: _pickDate,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: LabeledSection(
            label: _isEdit
                ? context.l10n.expenseTitleLabel
                : context.l10n.commonNote,
            gap: 6,
            child: TextField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: context.l10n.commonOptional,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOwner() {
    final groupsState = ref.watch(myGroupsProvider);
    final groups = _groups;
    final group = _sharedGroup;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OwnerToggle(
          label: context.l10n.commonWhoseIsIt,
          selected: _owner,
          onChanged: groups.isEmpty
              ? null
              : (owner) => setState(() => _owner = owner),
          hint: groupsState.isLoading
              ? null
              : groupsState.hasError
              ? context.l10n.groupsLoadFailed
              : OwnerToggle.noGroupHint,
        ),
        if (_isShared && groups.length > 1) ...[
          const SizedBox(height: AppSpacing.sectionGap),
          GroupPicker(
            groups: groups,
            selected: group,
            onSelected: (id) => setState(() {
              // The picked people belong to the old group.
              if (id != _groupId) _people.clear();
              _groupId = id;
            }),
          ),
        ],
        if (group != null) ...[
          const SizedBox(height: AppSpacing.sectionGap),
          SegmentedToggle<bool>(
            options: [
              (false, context.l10n.splitEqual),
              (true, context.l10n.splitCustom),
            ],
            selected: _custom,
            onChanged: (custom) => setState(() => _custom = custom),
          ),
          if (_custom)
            MemberChecklist(
              members: group.currentMembers,
              me: _me ?? '',
              selected: _people,
              onToggle: (id) => setState(
                () =>
                    _people.contains(id) ? _people.remove(id) : _people.add(id),
              ),
            ),
          const SizedBox(height: 8),
          if (_peopleOk)
            Text(_splitPreview(group), style: AppTextStyles.small)
          else
            _onlyMeHint(),
        ],
      ],
    );
  }

  /// "Kişiye özel" with nobody else picked: a group expense makes no sense.
  Widget _onlyMeHint() {
    return Row(
      children: [
        Expanded(
          child: Text(
            _people.isEmpty
                ? context.l10n.splitPickPeople
                : context.l10n.splitOnlyYou,
            style: AppTextStyles.small,
          ),
        ),
        if (_people.isNotEmpty)
          TextButton(
            onPressed: () => setState(() => _owner = ExpenseOwner.me),
            child: Text(context.l10n.commonOnlyMe),
          ),
      ],
    );
  }

  /// "Kişiye özel": "Ev · 2 kişi · senin payın ₺5,01". Otherwise
  /// "3 kişi · kişi başı ₺213,33", or with leftover kuruş (they go to the
  /// payer, like add_group_expense): "3 kişi · senin payın ₺213,34,
  /// diğerleri ₺213,33".
  String _splitPreview(GroupDetails group) {
    final picked = _peopleFor(group);
    final me = _me;
    if (picked != null && me != null) {
      final head = context.l10n.splitHead(group.group.name, picked.length);
      if (_amountKurus == 0) return context.l10n.splitEqualPreview(head);
      final shares = peopleSplit(_amountKurus, picked, me);
      return context.l10n.splitHeadYourShare(
        head,
        formatKurus(shares[me] ?? 0),
      );
    }
    final count = group.currentMembers.length;
    final people = context.l10n.splitHead(group.group.name, count);
    if (_amountKurus == 0) return context.l10n.splitEqualPreview(people);
    final split = equalSplit(_amountKurus, count);
    if (split.each == split.payer) {
      return context.l10n.splitPerPerson(people, formatKurus(split.each));
    }
    return context.l10n.splitYouAndOthers(
      people,
      formatKurus(split.payer),
      formatKurus(split.each),
    );
  }
}
