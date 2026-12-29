import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show mergeSort;
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/form_route.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';
import '../../../providers/wallet_provider.dart';
import '../../projects/screens/add_task_screen.dart';
import '../../settings/payment_methods_screen.dart';

/// Finished work with a price that nobody has paid yet, oldest first.
List<ProjectTask> tasksAwaitingPayment(Iterable<ProjectTask> tasks) {
  final waiting = [
    for (final task in tasks)
      if (task.isDone && !task.isPaid && !task.isArchived && task.cost > 0)
        task,
  ];
  DateTime finished(ProjectTask task) =>
      task.timerEndAt ?? task.endDate ?? task.startDate;
  mergeSort(waiting, compare: (a, b) => finished(a).compareTo(finished(b)));
  return waiting;
}

/// Asks which wallet received the money, then marks [task] paid and offers to
/// undo it. Closing the sheet changes nothing.
Future<void> markPaid(BuildContext context, ProjectTask task) async {
  final projects = context.read<ProjectProvider>();
  final overlay = Navigator.of(context).overlay;
  final walletId = await showAppSheet<String>(context, _WalletSheet(task));
  if (walletId == null) return;
  await projects.markTaskPaid(task.id, task.projectId, walletId);
  if (!(overlay?.mounted ?? false)) return;
  showUndoToast(
    overlay!,
    message: 'taskMarkedPaid'.tr(),
    onUndo: () => projects.undoPaid(task),
  );
}

class AwaitingPayment extends StatefulWidget {
  const AwaitingPayment({
    super.key,
    this.padding = EdgeInsets.zero,
    this.panel = false,
  });

  /// Draws the section in a card, as on Today.
  final bool panel;

  /// Around the section, and gone with it when nothing is waiting.
  final EdgeInsetsGeometry padding;

  @override
  State<AwaitingPayment> createState() => _AwaitingPaymentState();
}

class _AwaitingPaymentState extends State<AwaitingPayment> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final waiting = context.select<ProjectProvider, List<ProjectTask>>(
      (p) => tasksAwaitingPayment(
        p.projects.expand((project) => p.getTasks(project.id)),
      ),
    );
    if (waiting.isEmpty) return const SizedBox.shrink();
    final names = context.select<ProjectProvider, Map<String, String>>(
      (p) => {for (final project in p.projects) project.id: project.name},
    );
    final total = waiting.fold<double>(
      0,
      (sum, task) => sum + settings.convert(task.cost, task.currency),
    );
    // Phones keep the income and expense lists within reach.
    final limit = AppLayout.of(context).isCompact ? 2 : 4;
    final fold = !_expanded && waiting.length > limit + 1;
    final rows = Column(
      key: const ValueKey('awaiting-payment'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'awaitingPayment'.tr(),
            style: AppText.cardTitle(context),
          ),
        ),
        const SizedBox(height: 2),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              settings.formatMoney(total),
              key: const ValueKey('awaiting-total'),
              textDirection: TextDirection.ltr,
              style: AppText.total(
                context,
              ).copyWith(fontSize: 26, fontWeight: FontWeight.w500),
            ),
          ),
        ),
        for (final task in fold ? waiting.take(limit) : waiting)
          _Row(
            key: ValueKey('awaiting-${task.id}'),
            task: task,
            project: names[task.projectId] ?? '',
            amount: settings.formatMoney(task.cost, task.currency),
          ),
        if (fold)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CupertinoButton(
              key: const ValueKey('awaiting-show-all'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () => setState(() => _expanded = true),
              child: Text(
                'showAllCount'.tr(args: ['${waiting.length}']),
                style: AppText.body(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText(context),
                ),
              ),
            ),
          ),
      ],
    );
    return Padding(
      padding: widget.padding,
      child: widget.panel
          ? Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              decoration: AppCard.container(context, radius: AppRadius.lg),
              child: rows,
            )
          : rows,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.task,
    required this.project,
    required this.amount,
  });

  final ProjectTask task;
  final String project;
  final String amount;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.separator(context))),
    ),
    child: Row(
      children: [
        Expanded(
          child: CupertinoButton(
            padding: EdgeInsets.symmetric(
              vertical: AppDensity.space(context, 10, compact: 4),
            ),
            minimumSize: Size(44, AppDensity.space(context, 56, compact: 44)),
            onPressed: () => openForm<void>(
              context,
              AddTaskScreen(projectId: task.projectId, task: task),
            ),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(
                      context,
                    ).copyWith(fontWeight: FontWeight.w600, height: 1.35),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 12,
                    children: [
                      Text(
                        amount,
                        textDirection: TextDirection.ltr,
                        style: AppText.bodySecondary(context).copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.label.resolveFrom(context),
                        ),
                      ),
                      Text(
                        project,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.bodySecondary(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: CupertinoButton(
            key: ValueKey('mark-paid-${task.id}'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: const Size(44, 44),
            color: AppColors.elevatedBackground(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
            onPressed: () => markPaid(context, task),
            child: Text(
              'markPaid'.tr(),
              textAlign: TextAlign.center,
              style: AppText.bodySecondary(context).copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText(context),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _WalletSheet extends StatelessWidget {
  const _WalletSheet(this.task);

  final ProjectTask task;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final wallets = context.watch<WalletProvider>().paymentMethods;
    return SingleChildScrollView(
      key: const ValueKey('wallet-sheet'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('receivedInWallet'.tr(), style: AppText.sectionTitle(context)),
          const SizedBox(height: 6),
          Text(
            '${task.name}\n'
            '\u2066${settings.formatMoney(task.cost, task.currency)}\u2069',
            style: AppText.bodySecondary(context).copyWith(height: 1.5),
          ),
          const SizedBox(height: 8),
          for (final wallet in wallets)
            CupertinoButton(
              key: ValueKey('pay-into-${wallet.id}'),
              padding: const EdgeInsets.symmetric(vertical: 10),
              minimumSize: const Size(44, 52),
              onPressed: () => Navigator.pop(context, wallet.id),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: Color(wallet.color),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      wallet.name,
                      style: AppText.body(
                        context,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const CupertinoListTileChevron(),
                ],
              ),
            ),
          if (wallets.isEmpty) ...[
            Text('noPaymentMethods'.tr(), style: AppText.body(context)),
            CupertinoButton(
              onPressed: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                  NoAnimationPageRoute<void>(
                    builder: (_) => const PaymentMethodsScreen(),
                  ),
                );
              },
              child: Text('addPaymentMethod'.tr()),
            ),
          ],
        ],
      ),
    );
  }
}
