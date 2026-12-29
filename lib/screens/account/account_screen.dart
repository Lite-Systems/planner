import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:provider/provider.dart';

import '../../core/services/database_helper.dart';
import '../../core/sync/firebase_auth_service.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_list_section.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/app_ui.dart';
import '../../providers/account_provider.dart';
import '../../providers/settings_provider.dart';
import '../more/more_page.dart';
import '../../core/widgets/app_alert.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  static Future<bool> confirm(
    BuildContext context,
    String title,
    String message, {
    bool destructive = false,
  }) async =>
      await showCupertinoDialog<bool>(
        context: context,
        builder: (context) => AppAlert(
          title: Text(title.tr()),
          content: Text(message.tr()),
          actions: [
            AppAlertAction(
              onPressed: () => Navigator.pop(context, false),
              child: Text('cancel'.tr()),
            ),
            AppAlertAction(
              isDestructiveAction: destructive,
              onPressed: () => Navigator.pop(context, true),
              child: Text('confirm'.tr()),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final sync = account.sync;
    final disabled =
        account.working || account.switching || (sync?.busy ?? false);
    final groups = account.conflicts
        .map((c) => c['group_key']! as String)
        .toSet();
    return MorePage(
      title: 'accountSync'.tr(),
      children: [
        if (account.user?.email case final email?) ...[
          AppRow(
            leading: const AppRowIcon(CupertinoIcons.person),
            title: email,
            titleStyle: AppText.cardTitle(context),
            divider: false,
          ),
          const SizedBox(height: AppSpacing.lg),
        ] else ...[
          Text('accountDescription'.tr(), style: AppText.body(context)),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (!account.configured)
          _Notice([
            (FirebaseAuthService.instance.initializationError ??
                    'accountUnavailable')
                .tr(),
            'accountGuestInfo'.tr(),
          ])
        else if (account.user == null) ...[
          if (account.workingLocally) ...[
            _Notice(['accountWorkingLocally'.tr()]),
            const SizedBox(height: AppSpacing.lg),
          ],
          const _EmailAccountForm(),
          const SizedBox(height: AppSpacing.lg),
          Text('accountGuestInfo'.tr(), style: AppText.bodySecondary(context)),
        ] else ...[
          AppListSection(
            title: 'syncStatus'.tr(),
            trailing: sync?.busy == true
                ? const CupertinoActivityIndicator()
                : Text(
                    (sync?.errorKey != null
                            ? 'syncWaiting'
                            : groups.isNotEmpty
                            ? 'syncNeedsReview'
                            : (sync?.pendingCount ?? 0) > 0
                            ? 'syncPending'
                            : 'syncUpToDate')
                        .tr(),
                    style: AppText.body(context),
                  ),
            children: [
              AppOptionRow(
                title: 'syncPendingChanges'.tr(),
                value: '${sync?.pendingCount ?? 0}',
              ),
              AppOptionRow(
                title: 'syncLast'.tr(),
                value: sync?.lastSynced == null
                    ? 'syncNever'.tr()
                    : DateFormat.yMd(
                        context.locale.languageCode,
                      ).add_Hm().format(sync!.lastSynced!),
              ),
              AppOptionRow(
                title: 'syncNow'.tr(),
                icon: CupertinoIcons.arrow_2_circlepath,
                chevron: false,
                onTap: disabled ? null : () => sync?.syncNow(),
              ),
              if (sync?.errorKey case final key?) _Message(key),
            ],
          ),
          if (account.importAvailable)
            AppListSection(
              children: [
                AppOptionRow(
                  title: 'accountImport'.tr(),
                  subtitle: 'accountImportMessage'.tr(),
                  onTap: disabled ? null : () => _import(context, account),
                ),
              ],
            ),
          AppListSection(
            children: [
              AppOptionRow(
                title: 'accountSignOut'.tr(),
                subtitle: 'accountSignOutSubtitle'.tr(),
                onTap: disabled
                    ? null
                    : () async {
                        if (await confirm(
                          context,
                          'accountSignOut',
                          'accountSignOutMessage',
                        )) {
                          await account.signOut();
                        }
                      },
              ),
              AppOptionRow(
                title: 'accountClearCache'.tr(),
                subtitle: 'accountClearCacheSubtitle'.tr(),
                onTap: disabled
                    ? null
                    : () async {
                        if (await confirm(
                          context,
                          'accountClearCache',
                          'accountClearCacheMessage',
                        )) {
                          await account.clearDeviceCache();
                        }
                      },
              ),
              AppOptionRow(
                title: 'accountDelete'.tr(),
                danger: true,
                onTap: disabled ? null : () => _delete(context, account),
              ),
            ],
          ),
        ],
        if (groups.isNotEmpty)
          AppListSection(
            title: 'syncConflicts'.tr(),
            children: [
              for (final group in groups)
                AppOptionRow(
                  title: 'syncReviewChanges'.tr(),
                  subtitle: _groupTitle(group, account.conflicts),
                  onTap: disabled
                      ? null
                      : () => Navigator.of(context).push(
                          NoAnimationPageRoute(
                            builder: (_) => _ConflictScreen(group: group),
                          ),
                        ),
                ),
            ],
          ),
        if (account.errorKey case final key?) _Message(key),
        if (account.working)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: CupertinoActivityIndicator(),
          ),
        if (account.configured) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('accountFilesLocal'.tr(), style: AppText.bodySecondary(context)),
        ],
      ],
    );
  }

  Future<void> _import(BuildContext context, AccountProvider account) async {
    if (!await confirm(context, 'accountImportTitle', 'accountImportMessage')) {
      return;
    }
    await account.decideImport(
      import: true,
      guestPreferences: await SettingsProvider.guestPreferences(),
    );
  }

  Future<void> _delete(BuildContext context, AccountProvider account) async {
    if (!await confirm(
          context,
          'accountDelete',
          'accountDeleteMessage',
          destructive: true,
        ) ||
        !context.mounted) {
      return;
    }
    final password = await _passwordForDeletion(context);
    if (password != null && password.isNotEmpty) {
      await account.deleteAccount(password);
    }
  }

  Future<String?> _passwordForDeletion(BuildContext context) async {
    final controller = TextEditingController();
    try {
      return await showCupertinoDialog<String>(
        context: context,
        builder: (context) => AppAlert(
          title: Text('accountConfirmPassword'.tr()),
          content: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: CupertinoTextField(
              controller: controller,
              obscureText: true,
              placeholderStyle: AppText.placeholder(context),
              placeholder: 'accountPassword'.tr(),
            ),
          ),
          actions: [
            AppAlertAction(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.tr()),
            ),
            AppAlertAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context, controller.text),
              child: Text('accountDelete'.tr()),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  String _groupTitle(String group, List<Map<String, Object?>> conflicts) {
    final first = conflicts.firstWhere((c) => c['group_key'] == group);
    final remote = jsonDecode(first['remote']! as String) as Map;
    final data = remote['payload'] as Map;
    return (data['name'] ??
            data['title'] ??
            data['content'] ??
            'syncRelatedChanges'.tr())
        .toString();
  }
}

/// Why something did not work, or what happened.
class _Message extends StatelessWidget {
  const _Message(this.keyName);

  final String keyName;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Text(keyName.tr(), style: AppText.bodySecondary(context)),
    ),
  );
}

/// What to know before signing in, set apart from the page.
class _Notice extends StatelessWidget {
  const _Notice(this.lines);

  final List<String> lines;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: AppCard.container(context, radius: AppRadius.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        for (final line in lines) Text(line, style: AppText.body(context)),
      ],
    ),
  );
}

class _ConflictScreen extends StatefulWidget {
  const _ConflictScreen({required this.group});
  final String group;
  @override
  State<_ConflictScreen> createState() => _ConflictScreenState();
}

class _ConflictScreenState extends State<_ConflictScreen> {
  late Future<
    List<({Map<String, dynamic> remote, Map<String, dynamic>? local})>
  >
  _details;

  @override
  void initState() {
    super.initState();
    _details = _load();
  }

  Future<List<({Map<String, dynamic> remote, Map<String, dynamic>? local})>>
  _load() async {
    final remotes = await context.read<AccountProvider>().conflictDetails(
      widget.group,
    );
    final db = await DatabaseHelper.instance.database;
    final result =
        <({Map<String, dynamic> remote, Map<String, dynamic>? local})>[];
    for (final remote in remotes) {
      final entity = remote['entity'] as String;
      final payload = remote['payload'] as Map;
      final rows = await db.query(
        entity,
        where: entity == 'task_assignees' ? 'taskId=? AND memberId=?' : 'id=?',
        whereArgs: entity == 'task_assignees'
            ? [payload['taskId'], payload['memberId']]
            : [payload['id']],
      );
      result.add((
        remote: remote,
        local: rows.isEmpty ? null : Map<String, dynamic>.from(rows.first),
      ));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final sync = account.sync;
    return FutureBuilder(
      future: _details,
      builder: (context, snapshot) {
        final items = snapshot.data;
        final backup =
            items?.any((item) => item.remote['source'] == 'backup') ?? false;
        final busy = account.working || account.switching || sync?.busy == true;
        return MorePage(
          title: 'syncReviewChanges'.tr(),
          child: snapshot.hasError
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('syncRetryError'.tr(), style: AppText.body(context)),
                      AppTextButton(
                        label: 'syncNow'.tr(),
                        onPressed: () => setState(() => _details = _load()),
                      ),
                    ],
                  ),
                )
              : items == null
              ? const Center(child: CupertinoActivityIndicator())
              : null,
          children: [
            Text(
              (backup ? 'backupConflictExplanation' : 'syncConflictExplanation')
                  .tr(),
              style: AppText.body(context),
            ),
            const SizedBox(height: AppSpacing.xxl),
            for (final item in items ?? const []) ...[
              _Version(title: 'syncThisDevice', data: item.local),
              const SizedBox(height: AppSpacing.md),
              _Version(
                title: item.remote['source'] == 'backup'
                    ? 'backupVersion'
                    : 'syncCloudVersion',
                data: item.remote['deleted'] == true
                    ? null
                    : Map<String, dynamic>.from(item.remote['payload'] as Map),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
            for (final keepLocal in [true, false])
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: CupertinoButton.filled(
                  color: AppColors.primary(context),
                  foregroundColor: AppColors.onPrimary(context),
                  onPressed: busy ? null : () => _resolve(keepLocal: keepLocal),
                  child: Text(
                    (keepLocal
                            ? 'syncKeepDevice'
                            : backup
                            ? 'backupUseVersion'
                            : 'syncKeepCloud')
                        .tr(),
                  ),
                ),
              ),
            if (sync?.busy == true) const CupertinoActivityIndicator(),
            if (sync?.errorKey case final key?) _Message(key),
            if (account.errorKey case final key?) _Message(key),
          ],
        );
      },
    );
  }

  Future<void> _resolve({required bool keepLocal}) async {
    final account = context.read<AccountProvider>();
    await account.resolveConflict(widget.group, keepLocal: keepLocal);
    if (mounted &&
        account.errorKey == null &&
        !account.conflicts.any((c) => c['group_key'] == widget.group)) {
      Navigator.pop(context);
    }
  }
}

class _Version extends StatelessWidget {
  const _Version({required this.title, required this.data});

  /// A translation key.
  final String title;
  final Map<String, dynamic>? data;
  static const fields = [
    'name',
    'title',
    'content',
    'description',
    'details',
    'status',
    'cost',
    'amount',
    'currency',
    'startDate',
    'endDate',
    'date',
    'isPaid',
    'timeSpentInSeconds',
    'estimatedTime',
    'hourlyRate',
    'note',
    'phone',
    'email',
    'startingBalance',
    'value',
  ];
  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle(
      style: AppText.body(context),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: AppCard.container(context, radius: AppRadius.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title.tr(), style: AppText.cardTitle(context)),
            if (data == null) Text('syncDeleted'.tr()) else ..._fields(data!),
          ],
        ),
      ),
    );
  }

  List<Widget> _fields(Map<String, dynamic> data) => [
    for (final key in fields)
      if (data[key] != null && data[key].toString().isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text('${'syncField_$key'.tr()}: ${_value(key, data[key])}'),
        ),
    if (data['attachments'] != null)
      Text(
        'syncAttachmentCount'.tr(
          namedArgs: {
            'count':
                '${(jsonDecode(data['attachments'] as String) as List).length}',
          },
        ),
      ),
    if (data['subTasks'] != null)
      for (final sub in (jsonDecode(data['subTasks'] as String) as List))
        Text(
          '${sub['isDone'] == true ? '✓' : '○'} ${sub['text'] ?? sub['title'] ?? sub['name'] ?? ''}',
        ),
  ];

  String _value(String key, dynamic value) {
    if (key == 'isPaid') return (value == 1 ? 'paid' : 'unpaid').tr();
    if (key == 'status') return value.toString().tr();
    return value.toString();
  }
}

class _EmailAccountForm extends StatefulWidget {
  const _EmailAccountForm();
  @override
  State<_EmailAccountForm> createState() => _EmailAccountFormState();
}

class _EmailAccountFormState extends State<_EmailAccountForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _register = false;
  String? _message;

  Future<void> _submit() async {
    final account = context.read<AccountProvider>();
    if (_email.text.trim().isEmpty || !_email.text.contains('@')) {
      setState(() => _message = 'accountInvalidEmail');
      return;
    }
    if (_password.text.length < 6) {
      setState(() => _message = 'accountWeakPassword');
      return;
    }
    if (_register && _password.text != _confirmation.text) {
      setState(() => _message = 'accountPasswordsDiffer');
      return;
    }
    setState(() => _message = null);
    await account.authenticate(
      _email.text,
      _password.text,
      register: _register,
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final enabled = !account.working;
    return AutofillGroup(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: AppCard.container(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSegmented<bool>(
              groupValue: _register,
              children: {
                for (final register in [false, true])
                  register: AppSegmentLabel(
                    (register ? 'accountRegister' : 'accountSignIn').tr(),
                    selected: _register == register,
                  ),
              },
              onValueChanged: (value) {
                if (!enabled) return;
                setState(() {
                  _register = value;
                  _message = null;
                });
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            _Field(
              label: 'accountEmail'.tr(),
              controller: _email,
              enabled: enabled,
              keyboardType: TextInputType.emailAddress,
              autofillHint: AutofillHints.email,
              textInputAction: TextInputAction.next,
            ),
            _Field(
              label: 'accountPassword'.tr(),
              controller: _password,
              enabled: enabled,
              secret: true,
              autofillHint: _register
                  ? AutofillHints.newPassword
                  : AutofillHints.password,
              onSubmitted: _register ? null : _submit,
            ),
            if (_register)
              _Field(
                label: 'accountConfirmPassword'.tr(),
                controller: _confirmation,
                enabled: enabled,
                secret: true,
                onSubmitted: _submit,
              ),
            if (_message != null) _Message(_message!),
            CupertinoButton.filled(
              color: AppColors.primary(context),
              foregroundColor: AppColors.onPrimary(context),
              onPressed: enabled ? _submit : null,
              child: Text(
                (_register ? 'accountRegister' : 'accountSignIn').tr(),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Center(
              child: AppTextButton(
                label: 'accountForgotPassword'.tr(),
                onPressed: enabled ? () => _reset(account) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reset(AccountProvider account) async {
    if (!_email.text.contains('@')) {
      setState(() => _message = 'accountInvalidEmail');
      return;
    }
    final sent = await account.resetPassword(_email.text);
    if (mounted && sent) {
      setState(() => _message = 'accountPasswordResetSent');
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.enabled,
    this.secret = false,
    this.keyboardType,
    this.autofillHint,
    this.textInputAction,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final bool enabled;
  final bool secret;
  final TextInputType? keyboardType;
  final String? autofillHint;
  final TextInputAction? textInputAction;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => AppField(
    label: label,
    child: AppFocusRing(
      child: Semantics(
        label: label,
        child: CupertinoTextField(
          controller: controller,
          enabled: enabled,
          obscureText: secret,
          keyboardType: keyboardType,
          autofillHints: [?autofillHint],
          autocorrect: false,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
          style: AppText.body(context),
          padding: const EdgeInsets.all(14),
          decoration: AppCard.container(
            context,
            radius: AppRadius.md,
            color: AppColors.backgroundColor(context),
          ),
        ),
      ),
    ),
  );
}
