import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/icon_utils.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/app_pickers.dart';
import '../../models/payment_method.dart';
import '../../providers/wallet_provider.dart';
import '../../core/widgets/app_alert.dart';

int _defaultIconForType(PaymentMethodType type) => switch (type) {
  PaymentMethodType.cash => 0xe8cc,
  PaymentMethodType.visa => 0xe19f,
  PaymentMethodType.bank => 0xe84f,
};

class WalletEditorScreen extends StatefulWidget {
  const WalletEditorScreen({super.key, this.method});

  final PaymentMethod? method;

  @override
  State<WalletEditorScreen> createState() => _WalletEditorScreenState();
}

class _WalletEditorScreenState extends State<WalletEditorScreen> {
  static const _colors = [
    0xFF4CAF50,
    0xFF2196F3,
    0xFFFFC107,
    0xFF9C27B0,
    0xFF00BCD4,
    0xFF607D8B,
    0xFFFF5722,
  ];

  static const _icons = [
    0xe8cc,
    0xeacc,
    0xe870,
    0xe3f7,
    0xe1b1,
    0xe19f,
    0xe84f,
  ];

  late final TextEditingController _name;
  late final TextEditingController _cardNumber;
  late final TextEditingController _balance;
  late int _color;
  late int _icon;
  late PaymentMethodType _type;
  late bool _iconCustomized;
  late final String _snapshot;
  String? _nameError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.method;
    _name = TextEditingController(text: m?.name ?? '');
    _cardNumber = TextEditingController(text: m?.cardNumber ?? '');
    _balance = TextEditingController(
      text: m?.startingBalance.toString() ?? '0',
    );
    _type = m?.type ?? PaymentMethodType.cash;
    _color = m?.color ?? _colors.first;
    _icon = m?.icon ?? _defaultIconForType(_type);
    _iconCustomized = m != null;
    _snapshot = _serialize();
  }

  @override
  void dispose() {
    _name.dispose();
    _cardNumber.dispose();
    _balance.dispose();
    super.dispose();
  }

  String _serialize() =>
      '${_name.text}|${_cardNumber.text}|${_balance.text}|$_color|$_icon|$_type';

  bool _isDirty() => _serialize() != _snapshot;

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = 'pleaseEnterName'.tr());
      return;
    }
    setState(() => _saving = true);
    final provider = context.read<WalletProvider>();
    final method = PaymentMethod(
      id: widget.method?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      color: _color,
      icon: _icon,
      type: _type,
      cardNumber: _type == PaymentMethodType.visa
          ? _cardNumber.text.trim()
          : null,
      startingBalance: double.tryParse(_balance.text) ?? 0,
    );
    if (widget.method == null) {
      await provider.addPaymentMethod(method);
    } else {
      await provider.updatePaymentMethod(method);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final method = widget.method;
    if (method == null) return;
    final provider = context.read<WalletProvider>();
    final deleted = await showCupertinoDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (dialogContext) => AppAlert(
        title: Text('deletePaymentMethod'.tr()),
        content: Text(
          'deletePaymentMethodConfirm'.tr(namedArgs: {'name': method.name}),
        ),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
    if (deleted != true || !mounted) return;
    final ok = await provider.deletePaymentMethod(method.id);
    if (!ok && mounted) {
      await showCupertinoDialog<void>(
        useRootNavigator: false,
        context: context,
        builder: (noticeContext) => AppAlert(
          title: Text('cannotDelete'.tr()),
          content: Text('paymentMethodInUse'.tr()),
          actions: [
            AppAlertAction(
              child: Text('ok'.tr()),
              onPressed: () => Navigator.pop(noticeContext),
            ),
          ],
        ),
      );
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AppFormPage(
      title: widget.method == null
          ? 'addPaymentMethod'.tr()
          : 'editPaymentMethod'.tr(),
      changes: Listenable.merge([_name, _cardNumber, _balance]),
      isDirty: _isDirty,
      isSaving: _saving,
      onSave: _save,
      onDelete: widget.method == null ? null : _delete,
      deleteButtonKey: widget.method == null
          ? null
          : ValueKey('delete-wallet-${widget.method!.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppField(
            label: 'paymentMethods'.tr(),
            child: AppSegmented<PaymentMethodType>(
              groupValue: _type,
              onValueChanged: (value) {
                setState(() {
                  _type = value;
                  if (!_iconCustomized) {
                    _icon = _defaultIconForType(value);
                  }
                });
              },
              children: {
                PaymentMethodType.cash: Text('cash'.tr()),
                PaymentMethodType.visa: Text('visa'.tr()),
                PaymentMethodType.bank: Text('bank'.tr()),
              },
            ),
          ),
          if (_type == PaymentMethodType.visa) ...[
            const SizedBox(height: AppSpacing.md),
            AppField(
              label: 'cardNumber'.tr(),
              child: AppTextField(
                controller: _cardNumber,
                keyboardType: TextInputType.number,
                placeholder: '0000 0000 0000 0000',
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppField(
            label: 'methodName'.tr(),
            error: _nameError,
            child: AppTextField(
              controller: _name,
              placeholder: 'enterMethodName'.tr(),
              error: _nameError != null,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppField(
            label: 'startingBalance'.tr(),
            child: AppTextField(
              controller: _balance,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              placeholder: '0.00',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('pickColor'.tr(), style: AppText.caption(context)),
          const SizedBox(height: AppSpacing.sm),
          AppColorPicker(
            colors: [for (final c in _colors) Color(c)],
            selected: Color(_color),
            onSelected: (c) => setState(() => _color = c.toARGB32()),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('pickIcon'.tr(), style: AppText.caption(context)),
          const SizedBox(height: AppSpacing.sm),
          AppIconPicker(
            icons: _icons,
            selected: _icon,
            onSelected: (code) => setState(() {
              _icon = code;
              _iconCustomized = true;
            }),
            iconBuilder: (code, selected) => FaIcon(
              IconUtils.getIconData(code),
              size: 20,
              color: selected
                  ? AppColors.primaryText(context)
                  : AppColors.secondaryLabel(context),
            ),
          ),
        ],
      ),
    );
  }
}
