import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/no_animation_route.dart';
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/core/widgets/app_pickers.dart';
import 'package:planner/models/expense.dart';
import 'package:planner/models/expense_category.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/providers/expenses_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/expenses/expense_categories_screen.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

class AddExpenseScreen extends StatefulWidget {
  final Expense? expense;
  final String? prefilledTaskId;
  final String? prefilledTaskName;
  final double? prefilledAmount;

  const AddExpenseScreen({
    super.key,
    this.expense,
    this.prefilledTaskId,
    this.prefilledTaskName,
    this.prefilledAmount,
  });

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _scrollController = ScrollController();
  final _amountFocus = FocusNode();
  final _titleFocus = FocusNode();
  final _amountKey = GlobalKey();
  final _titleKey = GlobalKey();
  final _categoryKey = GlobalKey();
  DateTime _date = DateTime.now();
  String? _selectedCategoryId;
  String? _selectedPaymentMethodId;
  String _currency = 'EGP';
  bool _isSaving = false;
  String? _titleError;
  String? _amountError;
  String? _categoryError;
  late final String _snapshot;
  late final _changes = Listenable.merge([
    _titleController,
    _amountController,
    _noteController,
  ]);

  @override
  void initState() {
    super.initState();
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    _currency = settings.expensesCurrency;

    if (widget.expense != null) {
      final e = widget.expense!;
      _titleController.text = e.title;
      _amountController.text = e.amount.toString();
      _noteController.text = e.note ?? '';
      _date = e.date;
      _selectedCategoryId = e.categoryId;
      _selectedPaymentMethodId = e.paymentMethodId;
      _currency = e.currency;
    } else if (widget.prefilledTaskName != null) {
      _titleController.text = widget.prefilledTaskName!;
      _amountController.text = widget.prefilledAmount?.toStringAsFixed(2) ?? '';
    }
    _snapshot = _serialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.expense == null) _amountFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    _scrollController.dispose();
    _amountFocus.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  String _serialize() => [
    _amountController.text,
    _titleController.text,
    _date.toIso8601String(),
    _selectedCategoryId ?? '',
    _selectedPaymentMethodId ?? '',
    _noteController.text,
    _currency,
  ].join('\u0001');

  bool _isDirty() => _serialize() != _snapshot;

  bool _validate() {
    _titleError = _titleController.text.trim().isEmpty
        ? 'pleaseEnterName'.tr()
        : null;
    final amount = double.tryParse(_amountController.text);
    _amountError = (amount == null || amount <= 0) ? 'invalidInput'.tr() : null;
    _categoryError = _selectedCategoryId == null ? 'selectCategory'.tr() : null;
    setState(() {});
    return _titleError == null &&
        _amountError == null &&
        _categoryError == null;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_validate()) {
      if (_amountError != null) {
        await focusFirstInvalidField(
          context,
          _scrollController,
          _amountKey,
          _amountFocus,
        );
      } else if (_titleError != null) {
        await focusFirstInvalidField(
          context,
          _scrollController,
          _titleKey,
          _titleFocus,
        );
      } else if (_categoryKey.currentContext != null) {
        await Scrollable.ensureVisible(
          _categoryKey.currentContext!,
          duration: const Duration(milliseconds: 200),
        );
      }
      return;
    }
    setState(() => _isSaving = true);

    try {
      final provider = Provider.of<ExpensesProvider>(context, listen: false);
      final expense = Expense(
        id: widget.expense?.id ?? const Uuid().v4(),
        title: _titleController.text.trim(),
        amount: double.parse(_amountController.text),
        date: _date,
        categoryId: _selectedCategoryId!,
        paymentMethodId: _selectedPaymentMethodId,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        taskId: widget.expense?.taskId ?? widget.prefilledTaskId,
        currency: _currency,
      );

      if (widget.expense != null) {
        await provider.updateExpense(expense);
      } else {
        await provider.addExpense(expense);
      }

      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        await showCupertinoDialog<void>(
          useRootNavigator: false,
          context: context,
          builder: (context) => CupertinoAlertDialog(
            content: Text('saveFailed'.tr()),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(context),
                child: Text('confirm'.tr()),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
      context,
      initial: _date,
      max: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickCurrency() async {
    const currencies = ['EGP', 'USD', 'SAR'];
    final picked = await showAppPicker<String>(
      context: context,
      title: 'selectCurrency'.tr(),
      options: currencies,
      current: _currency,
      label: (c) => c,
    );
    if (picked == null || picked is! String) return;
    setState(() => _currency = picked);
  }

  Future<void> _pickWallet(List<PaymentMethod> methods) async {
    final picked = await showAppPicker<PaymentMethod>(
      context: context,
      title: 'selectPaymentMethod'.tr(),
      options: methods,
      current: _selectedPaymentMethodId == null
          ? null
          : methods.where((m) => m.id == _selectedPaymentMethodId).firstOrNull,
      label: (m) => m.name,
      allowNone: true,
    );
    if (picked == null) return;
    if (identical(picked, appPickerNone)) {
      setState(() => _selectedPaymentMethodId = null);
      return;
    }
    setState(() => _selectedPaymentMethodId = (picked as PaymentMethod).id);
  }

  String? _walletLabel(WalletProvider wallet) {
    if (_selectedPaymentMethodId == null) return null;
    return wallet.paymentMethods
        .where((m) => m.id == _selectedPaymentMethodId)
        .firstOrNull
        ?.name;
  }

  void _addCategory() => Navigator.of(
    context,
  ).push(NoAnimationPageRoute(builder: (_) => const ExpenseCategoriesScreen()));

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.expense != null;
    final isFromTask =
        widget.prefilledTaskId != null || (widget.expense?.taskId != null);
    final title = isEdit ? 'editExpense'.tr() : 'addExpense'.tr();
    final locale = context.locale.toString();
    final dateLabel = DateFormat.yMMMd(locale).format(_date);

    return AppFormPage(
      title: title,
      changes: _changes,
      isDirty: _isDirty,
      isSaving: _isSaving,
      onSave: _save,
      scrollController: _scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isFromTask)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.link,
                    size: 14,
                    color: AppColors.primaryText(context),
                  ),
                  const SizedBox(width: AppSpacing.sm - 2),
                  Expanded(
                    child: Text(
                      'autoExpenseFromTask'.tr(),
                      style: AppText.micro(
                        context,
                      ).copyWith(color: AppColors.primaryText(context)),
                    ),
                  ),
                ],
              ),
            ),
          KeyedSubtree(
            key: _amountKey,
            child: AppField(
              label: 'amountPlaceholder'.tr(),
              error: _amountError,
              child: AppAmountField(
                controller: _amountController,
                focusNode: _amountFocus,
                currencyLabel: _currency,
                onPickCurrency: _pickCurrency,
                error: _amountError != null,
                onChanged: (_) => setState(() => _amountError = null),
              ),
            ),
          ),
          KeyedSubtree(
            key: _titleKey,
            child: AppField(
              label: 'titlePlaceholder'.tr(),
              error: _titleError,
              child: AppTextField(
                controller: _titleController,
                focusNode: _titleFocus,
                error: _titleError != null,
                onChanged: (_) => setState(() => _titleError = null),
              ),
            ),
          ),
          AppField(
            label: 'dateLabel'.tr(),
            child: AppPickerField(
              value: dateLabel,
              placeholder: 'dateLabel'.tr(),
              onTap: _pickDate,
            ),
          ),
          KeyedSubtree(
            key: _categoryKey,
            child: Selector<ExpensesProvider, List<ExpenseCategory>>(
              // A copy: the provider changes its list in place.
              selector: (_, p) => [...p.categories],
              builder: (context, categories, _) => AppField(
                label: 'selectCategory'.tr(),
                error: _categoryError,
                child: categories.isEmpty
                    ? AppNoCategories(onAdd: _addCategory)
                    : Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final cat in categories)
                            AppFilterChip(
                              label: cat.name,
                              selected: _selectedCategoryId == cat.id,
                              icon: ExpenseCategoriesScreen.iconForCode(
                                cat.icon,
                              ),
                              onTap: () => setState(() {
                                _selectedCategoryId = cat.id;
                                _categoryError = null;
                              }),
                            ),
                        ],
                      ),
              ),
            ),
          ),
          Selector<WalletProvider, List<PaymentMethod>>(
            // A copy: the provider changes its list in place.
            selector: (_, w) => [...w.paymentMethods],
            builder: (context, methods, _) => AppField(
              label: 'selectPaymentMethod'.tr(),
              child: AppPickerField(
                value: _walletLabel(context.read<WalletProvider>()),
                placeholder: 'selectPaymentMethod'.tr(),
                onTap: () => _pickWallet(methods),
              ),
            ),
          ),
          AppField(
            label: 'noteOptional'.tr(),
            child: AppTextField(controller: _noteController, maxLines: 3),
          ),
        ],
      ),
    );
  }
}
