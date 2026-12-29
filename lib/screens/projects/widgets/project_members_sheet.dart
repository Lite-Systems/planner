import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/core/widgets/app_sheet.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/models/project_member.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../../core/widgets/app_alert.dart';

class ProjectMembersSheet extends StatelessWidget {
  const ProjectMembersSheet({super.key, required this.projectId});

  final String projectId;

  static Future<void> show(BuildContext context, String projectId) {
    return showAppSheet(
      context,
      ProjectMembersSheet(projectId: projectId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.65,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'members'.tr(),
                    style: AppText.sectionTitle(context),
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => _showMemberForm(context),
                  child: Text('addMember'.tr()),
                ),
              ],
            ),
          ),
          Expanded(
            child: Consumer<ProjectProvider>(
              builder: (_, provider, _) {
                final members = provider.getMembers(projectId);
                if (members.isEmpty) {
                  return Center(
                    child: Text(
                      'noMembers'.tr(),
                      style: AppText.bodySecondary(context),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  itemCount: members.length,
                  separatorBuilder: (_, _) => Container(
                    height: 0.5,
                    color: AppColors.separator(context),
                  ),
                  itemBuilder: (_, i) {
                    final m = members[i];
                    return CupertinoListTile(
                      onTap: () => _showMemberForm(context, member: m),
                      leading: _Avatar(member: m),
                      title: Text(m.name),
                      subtitle: m.phone != null && m.phone!.isNotEmpty
                          ? Text(m.phone!)
                          : (m.email != null && m.email!.isNotEmpty
                                ? Text(m.email!)
                                : null),
                      trailing: const CupertinoListTileChevron(),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showMemberForm(
    BuildContext context, {
    ProjectMember? member,
  }) => showAppSheet<void>(
    context,
    _MemberFormSheet(projectId: projectId, member: member),
  );
}

class _MemberFormSheet extends StatefulWidget {
  const _MemberFormSheet({required this.projectId, this.member});

  final String projectId;
  final ProjectMember? member;

  @override
  State<_MemberFormSheet> createState() => _MemberFormSheetState();
}

class _MemberFormSheetState extends State<_MemberFormSheet> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late int _color;

  @override
  void initState() {
    super.initState();
    final m = widget.member;
    _name = TextEditingController(text: m?.name ?? '');
    _phone = TextEditingController(text: m?.phone ?? '');
    _email = TextEditingController(text: m?.email ?? '');
    _color = m?.color ?? AppColors.categoryPalette.first.toARGB32();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final provider = context.read<ProjectProvider>();
    final next = ProjectMember(
      id: widget.member?.id ?? const Uuid().v4(),
      projectId: widget.projectId,
      name: name,
      phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      email: _email.text.trim().isEmpty ? null : _email.text.trim(),
      color: _color,
    );
    if (widget.member == null) {
      await provider.addMember(next);
    } else {
      await provider.updateMember(next);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final member = widget.member;
    if (member == null) return;
    final ok = await showCupertinoDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (ctx) => AppAlert(
        title: Text('deleteMember'.tr()),
        content: Text(
          'deleteMemberConfirm'.tr(namedArgs: {'name': member.name}),
        ),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<ProjectProvider>().deleteMember(
      member.id,
      widget.projectId,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        top: AppSpacing.xl,
        bottom: AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.member == null ? 'addMember'.tr() : 'editMember'.tr(),
            style: AppText.sectionTitle(context),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppField(
            label: 'memberName'.tr(),
            child: AppTextField(
              controller: _name,
              placeholder: 'memberName'.tr(),
            ),
          ),
          AppField(
            label: 'memberPhone'.tr(),
            child: AppTextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              placeholder: 'memberPhone'.tr(),
            ),
          ),
          AppField(
            label: 'memberEmail'.tr(),
            child: AppTextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              placeholder: 'memberEmail'.tr(),
            ),
          ),
          Text('pickColor'.tr(), style: AppText.caption(context)),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final c in AppColors.categoryPalette)
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => setState(() => _color = c.toARGB32()),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: _color == c.toARGB32()
                          ? Border.all(
                              color: AppColors.label.resolveFrom(context),
                              width: 2,
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          if (widget.member != null) ...[
            const SizedBox(height: AppSpacing.md),
            CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: _delete,
              child: Text(
                'delete'.tr(),
                style: AppText.body(context).copyWith(
                  color: AppColors.danger(context),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          CupertinoButton.filled(
            color: AppColors.primary(context),
            onPressed: _save,
            child: Text(
              'save'.tr(),
              style: AppText.cardTitle(context).copyWith(
                color: AppColors.onPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.member});
  final ProjectMember member;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color(member.color).withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      child: Text(
        member.initials,
        style: AppText.micro(context).copyWith(
          fontWeight: FontWeight.w600,
          color: Color(member.color),
        ),
      ),
    );
  }
}
