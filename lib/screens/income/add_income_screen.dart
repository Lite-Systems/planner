import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/no_animation_route.dart';
import 'package:planner/core/utils/currency_helper.dart';
import 'package:planner/models/income_category.dart';
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/core/widgets/app_pickers.dart';
import 'package:planner/models/income.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'income_categories_screen.dart';

class AddIncomeScreen extends StatefulWidget {
  final Income? income;

  const AddIncomeScreen({super.key, this.income});

  @override
  State<AddIncomeScreen> createState() => _AddIncomeScreenState();
}

class _AddIncomeScreenState extends State<AddIncomeScreen> {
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
  String _currency = CurrencyHelper.egp;
  bool _isSaving = false;
  String? _amountError;
  String? _titleError;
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
    _currency = settings.currency;
    if (widget.income != null) {
      final e = widget.income!;
      _titleController.text = e.title;
      _amountController.text = e.amount.toString();
      _noteController.text = e.note ?? '';
      _date = e.date;
      _selectedCategoryId = e.categoryId;
      _selectedPaymentMethodId = e.paymentMethodId;
      _currency = CurrencyHelper.normalize(e.currency);
    }
    _snapshot = _serialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.income == null) _amountFocus.requestFocus();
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
    final amount = double.tryParse(_amountController.text) ?? 0;
    _amountError = amount <= 0 ? 'invalidInput'.tr() : null;
    _titleError = _titleController.text.trim().isEmpty
        ? 'pleaseEnterName'.tr()
        : null;
    _categoryError = _selectedCategoryId == null ? 'selectCategory'.tr() : null;
    setState(() {});
    return _amountError == null &&
        _titleError == null &&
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
      } else if (_categoryError != null) {
        await Scrollable.ensureVisible(
          _categoryKey.currentContext!,
          duration: const Duration(milliseconds: 200),
        );
      }
      return;
    }
    setState(() => _isSaving = true);
    try {
      final provider = Provider.of<IncomeProvider>(context, listen: false);
      final income = Income(
        id: widget.income?.id ?? const Uuid().v4(),
        title: _titleController.text.trim(),
        amount: double.parse(_amountController.text),
        date: _date,
        categoryId: _selectedCategoryId!,
        paymentMethodId: _selectedPaymentMethodId,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        taskId: widget.income?.taskId,
        currency: _currency,
      );
      if (widget.income != null) {
        await provider.updateIncome(income);
      } else {
        await provider.addIncome(income);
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
    final picked = await showAppPicker<String>(
      context: context,
      title: 'selectCurrency'.tr(),
      options: CurrencyHelper.codes,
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
  ).push(NoAnimationPageRoute(builder: (_) => const IncomeCategoriesScreen()));

  @override
  Widget build(BuildContext context) {
    final title = widget.income == null ? 'addIncome'.tr() : 'editIncome'.tr();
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
          if (widget.income?.taskId != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Text(
                'autoIncomeFromTask'.tr(),
                style: AppText.micro(context),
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
            child: Selector<IncomeProvider, List<IncomeCategory>>(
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
              label: 'selectPaymentMethodLabel'.tr(),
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
