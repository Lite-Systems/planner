import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/icon_utils.dart';
import '../../../core/utils/project_colors.dart';
import '../../../models/project.dart';
import '../../../providers/project_provider.dart';

/// The project's icon on a tint of its colour. The project's name always
/// stands beside it, so colour is never the only way to tell projects apart.
class ProjectMark extends StatelessWidget {
  const ProjectMark({super.key, required this.project, this.size = 22});

  final Project project;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = context.select<ProjectProvider, int>(
      (p) => p.projectColor(project.id),
    );
    final icon = project.usesIconCover ? project.icon : null;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ProjectColors.tint(context, color),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: FaIcon(
        icon == null ? FontAwesomeIcons.briefcase : IconUtils.getIconData(icon),
        size: size * 0.5,
        color: ProjectColors.ink(context, color),
      ),
    );
  }
}
