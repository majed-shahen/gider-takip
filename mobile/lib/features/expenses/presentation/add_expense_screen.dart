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
import '../../../core/widgets/category_chip.dart';
import '../../../core/widgets/labeled_section.dart';
import '../../../core/widgets/owner_toggle.dart';
import '../../../core/widgets/save_button.dart';
import '../../budget/data/budget_progress.dart';
import '../../budget/providers/budget_providers.dart';
import '../../groups/data/equal_split.dart';
import '../../groups/data/group.dart';
import '../../groups/data/groups_repository.dart';
import '../../groups/providers/groups_providers.dart';
import '../providers/expenses_provider.dart';
import 'widgets/entry_mode_tabs.dart';

/// Gider Ekle — docs/design/screens/AddExpense.dc.html
///
/// With [groupId] (opened from a group's "Ortak gider ekle") the form starts
/// on "Ortak ev" with that group chosen.
class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key, this.groupId});

  final String? groupId;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  int _amountKurus = 0;
  ExpenseCategory? _category;
  DateTime _date = _today();
  bool _saving = false;
  String? _error;

  late ExpenseOwner _owner = widget.groupId == null
      ? ExpenseOwner.me
      : ExpenseOwner.shared;

  /// The group picked for a shared expense (see [_sharedGroup]).
  late String? _groupId = widget.groupId;

  final _noteController = TextEditingController();
  late final _dateController = TextEditingController(text: formatTrDate(_date));

  /// My groups, or none while they load / after an error. (Read here; the
  /// build watches myGroupsProvider in [_buildOwner].)
  List<GroupDetails> get _groups =>
      ref.read(myGroupsProvider).value ?? const [];

  /// The group a shared expense goes to: the picked one, or the only one.
  /// Null when the expense is personal or no group is picked yet.
  GroupDetails? get _sharedGroup {
    final groups = _groups;
    if (_owner != ExpenseOwner.shared || groups.isEmpty) return null;
    if (groups.length == 1) return groups.single;
    for (final g in groups) {
      if (g.group.id == _groupId) return g;
    }
    return null;
  }

  bool get _isShared => _owner == ExpenseOwner.shared && _groups.isNotEmpty;

  bool get _canSave =>
      _amountKurus > 0 &&
      _category != null &&
      (!_isShared || _sharedGroup != null);

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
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
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 2, today.month, today.day),
      lastDate: today,
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateController.text = formatTrDate(picked);
    });
  }

  /// Saves to public.expenses; the form closes only once it's saved.
  Future<void> _save() async {
    if (_saving) return;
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
        await notifier.addGroupExpense(group.group.id, expense);
      }
    } catch (error) {
      // Logged by the repository; the form stays so nothing is lost. Shown
      // above the button (a SnackBar would cover it and block a retry).
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = groupErrorCode(error) == 'not_a_member'
            ? 'Artık bu grubun üyesi değilsin.'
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

  @override
  Widget build(BuildContext context) {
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
                    EntryModeTabs(
                      // Replace this form so Back returns to the tab the
                      // user came from.
                      onScan: () => context.pushReplacement(AppRoutes.scan),
                      onBills: () => context.pushReplacement(AppRoutes.bills),
                    ),
                    const SizedBox(height: AppSpacing.sectionGap),
                    AmountInputCard(
                      onChanged: (kurus) =>
                          setState(() => _amountKurus = kurus),
                    ),
                    const SizedBox(height: AppSpacing.sectionGap),
                    _buildCategories(),
                    const SizedBox(height: AppSpacing.sectionGap),
                    _buildDateAndNote(),
                    const SizedBox(height: AppSpacing.sectionGap),
                    _buildOwner(),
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

  Widget _buildHeader() {
    return Row(
      children: [
        AppIconButton(icon: Icons.close, semanticLabel: 'Kapat', onTap: _close),
        Expanded(
          child: Text(
            'Gider ekle',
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
      label: 'Kategori',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final category in ExpenseCategory.manualEntryChoices)
            CategoryChip(
              label: category.label,
              selected: category == _category,
              // Tapping the selected chip again clears it.
              onTap: () => setState(
                () => _category = category == _category ? null : category,
              ),
            ),
          // Custom categories come later.
          const CategoryChip.add(label: '+ Yeni', onTap: null),
        ],
      ),
    );
  }

  Widget _buildDateAndNote() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: LabeledSection(
            label: 'Tarih',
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
            label: 'Not',
            gap: 6,
            child: TextField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'İsteğe bağlı'),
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
          label: 'Bu gider kime ait?',
          selected: _owner,
          onChanged: groups.isEmpty
              ? null
              : (owner) => setState(() => _owner = owner),
          hint: groupsState.isLoading
              ? null
              : groupsState.hasError
              ? 'Gruplar yüklenemedi.'
              : OwnerToggle.noGroupHint,
        ),
        if (_isShared && groups.length > 1) ...[
          const SizedBox(height: AppSpacing.sectionGap),
          LabeledSection(
            label: 'Hangi grup?',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in groups)
                  CategoryChip(
                    label: g.group.name,
                    selected: g == group,
                    onTap: () => setState(() => _groupId = g.group.id),
                  ),
              ],
            ),
          ),
        ],
        if (group != null) ...[
          const SizedBox(height: 8),
          Text(_splitPreview(group), style: AppTextStyles.small),
        ],
      ],
    );
  }

  /// "3 kişi · kişi başı ₺213,33", or with leftover kuruş (they go to the
  /// payer, like add_group_expense): "3 kişi · senin payın ₺213,34,
  /// diğerleri ₺213,33".
  String _splitPreview(GroupDetails group) {
    final count = group.currentMembers.length;
    final people = '${group.group.name} · $count kişi';
    if (_amountKurus == 0) return '$people · eşit bölünür';
    final split = equalSplit(_amountKurus, count);
    if (split.each == split.payer) {
      return '$people · kişi başı ${formatKurus(split.each)}';
    }
    return '$people · senin payın ${formatKurus(split.payer)}, '
        'diğerleri ${formatKurus(split.each)}';
  }
}
