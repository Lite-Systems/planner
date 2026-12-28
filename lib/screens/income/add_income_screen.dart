import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/currency_helper.dart';
import 'package:planner/models/income.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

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
  DateTime _date = DateTime.now();
  String? _selectedCategoryId;
  String? _selectedPaymentMethodId;
  String _currency = CurrencyHelper.egp;
  bool _isSaving = false;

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
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_titleController.text.trim().isEmpty ||
        (double.tryParse(_amountController.text) ?? 0) <= 0 ||
        _selectedCategoryId == null) {
      return;
    }
    setState(() => _isSaving = true);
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
  }

  Widget _label(String key) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(key.tr(), style: AppText.bodySecondary(context)),
  );

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text(
          widget.income == null ? 'addIncome'.tr() : 'editIncome'.tr(),
        ),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const CupertinoActivityIndicator()
              : Text('save'.tr()),
        ),
      ),
      child: SafeArea(
        child: AppLayout.constrain(
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _label('titlePlaceholder'),
              CupertinoTextField(
                decoration: AppCard.container(context, radius: AppRadius.md),
                controller: _titleController,
                placeholder: 'titlePlaceholder'.tr(),
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              _label('amountPlaceholder'),
              Row(
                children: [
                  Expanded(
                    child: CupertinoTextField(
                      decoration: AppCard.container(
                        context,
                        radius: AppRadius.md,
                      ),
                      controller: _amountController,
                      placeholder: 'amountPlaceholder'.tr(),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      padding: const EdgeInsets.all(12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CupertinoButton(
                    color: AppColors.elevatedBackground(context),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    minimumSize: const Size(44, 48),
                    onPressed: () {
                      showCupertinoModalPopup(
                        useRootNavigator: false,
                        context: context,
                        builder: (_) => CupertinoActionSheet(
                          actions: CurrencyHelper.codes
                              .map(
                                (c) => CupertinoActionSheetAction(
                                  onPressed: () {
                                    setState(() => _currency = c);
                                    Navigator.pop(context);
                                  },
                                  child: Text(c),
                                ),
                              )
                              .toList(),
                          cancelButton: CupertinoActionSheetAction(
                            onPressed: () => Navigator.pop(context),
                            child: Text('cancel'.tr()),
                          ),
                        ),
                      );
                    },
                    child: Text(
                      _currency,
                      style: AppText.body(
                        context,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Consumer<IncomeProvider>(
                builder: (_, provider, _) => provider.categories.isEmpty
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('selectCategory'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final cat in provider.categories)
                                AppFilterChip(
                                  label: cat.name,
                                  selected: _selectedCategoryId == cat.id,
                                  onTap: () => setState(
                                    () => _selectedCategoryId = cat.id,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
              ),
              _label('selectPaymentMethodLabel'),
              Consumer<WalletProvider>(
                builder: (_, wallet, _) {
                  return CupertinoButton(
                    color: AppColors.cardBackground(context),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    padding: const EdgeInsets.all(12),
                    minimumSize: const Size(44, 48),
                    onPressed: () {
                      showCupertinoModalPopup(
                        useRootNavigator: false,
                        context: context,
                        builder: (_) => CupertinoActionSheet(
                          actions: [
                            CupertinoActionSheetAction(
                              onPressed: () {
                                setState(() => _selectedPaymentMethodId = null);
                                Navigator.pop(context);
                              },
                              child: Text('none'.tr()),
                            ),
                            ...wallet.paymentMethods.map(
                              (m) => CupertinoActionSheetAction(
                                onPressed: () {
                                  setState(
                                    () => _selectedPaymentMethodId = m.id,
                                  );
                                  Navigator.pop(context);
                                },
                                child: Text(m.name),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            wallet.paymentMethods
                                    .where(
                                      (m) => m.id == _selectedPaymentMethodId,
                                    )
                                    .firstOrNull
                                    ?.name ??
                                'selectPaymentMethod'.tr(),
                            style: AppText.body(context),
                          ),
                        ),
                        const CupertinoListTileChevron(),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              _label('noteOptional'),
              CupertinoTextField(
                decoration: AppCard.container(context, radius: AppRadius.md),
                controller: _noteController,
                placeholder: 'noteOptional'.tr(),
                padding: const EdgeInsets.all(12),
                maxLines: 3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
