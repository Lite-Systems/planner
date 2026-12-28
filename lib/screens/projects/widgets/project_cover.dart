import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/icon_utils.dart';
import '../../../models/project.dart';

/// The project's image or icon, decoded at the size it is shown.
class ProjectCover extends StatelessWidget {
  const ProjectCover({super.key, required this.project, this.size = 48});

  final Project project;
  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.27);
    Widget tile(FaIconData icon, Color background, Color foreground) =>
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background, borderRadius: radius),
          child: Center(
            child: FaIcon(icon, size: size * 0.46, color: foreground),
          ),
        );
    final placeholder = tile(
      FontAwesomeIcons.briefcase,
      AppColors.elevatedBackground(context),
      AppColors.secondaryLabel(context),
    );

    if (project.usesIconCover) {
      return tile(
        IconUtils.getIconData(project.icon ?? 0xe19f),
        AppColors.elevatedBackground(context),
        AppColors.primaryText(context),
      );
    }
    final path = project.imagePath;
    if (path == null) return placeholder;
    return ClipRRect(
      borderRadius: radius,
      child: Image.file(
        File(path),
        width: size,
        height: size,
        // Width only: giving both would squash photos that are not square.
        cacheWidth: (size * 2 * MediaQuery.devicePixelRatioOf(context)).round(),
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
