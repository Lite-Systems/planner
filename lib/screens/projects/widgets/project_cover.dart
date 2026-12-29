import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/icon_utils.dart';
import '../../../core/utils/project_colors.dart';
import '../../../models/project.dart';
import '../../../providers/project_provider.dart';
import 'project_mark.dart';

/// The project's photo, or its [ProjectMark].
class ProjectCover extends StatelessWidget {
  const ProjectCover({super.key, required this.project, this.size = 48});

  final Project project;
  final double size;

  @override
  Widget build(BuildContext context) {
    final mark = ProjectMark(project: project, size: size);
    final path = project.imagePath;
    if (path == null || project.usesIconCover) return mark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: _Photo(
        path: path,
        width: size,
        height: size,
        // Landscape photos are cropped at the sides, so they need more.
        decodeWidth: size * 2,
        fallback: mark,
      ),
    );
  }
}

/// The wide cover at the top of a project's card: its photo, or its icon on
/// its colour.
class ProjectBanner extends StatelessWidget {
  const ProjectBanner({
    super.key,
    required this.project,
    required this.width,
    required this.height,
  });

  final Project project;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final drawn = IconBanner(
      color: context.select<ProjectProvider, int>(
        (p) => p.projectColor(project.id),
      ),
      icon: project.usesIconCover ? project.icon : null,
      height: height,
    );
    final path = project.imagePath;
    if (path == null || project.usesIconCover) return drawn;
    return _Photo(
      path: path,
      width: double.infinity,
      height: height,
      decodeWidth: width,
      fallback: drawn,
    );
  }
}

/// A large icon that runs off the lower edge of a tinted band.
class IconBanner extends StatelessWidget {
  const IconBanner({
    super.key,
    required this.color,
    required this.icon,
    required this.height,
  });

  /// Index in [ProjectColors.hues].
  final int color;

  /// Null shows a briefcase, as [ProjectMark] does.
  final int? icon;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Container(
      height: height,
      width: double.infinity,
      color: ProjectColors.tint(context, color),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(
            end: 18,
            top: height * 0.24,
            child: FaIcon(
              icon == null
                  ? FontAwesomeIcons.briefcase
                  : IconUtils.getIconData(icon!),
              size: height * 0.9,
              color: ProjectColors.hue(context, color).withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A photo decoded no larger than it is shown.
class _Photo extends StatelessWidget {
  const _Photo({
    required this.path,
    required this.width,
    required this.height,
    required this.decodeWidth,
    required this.fallback,
  });

  final String path;
  final double width;
  final double height;
  final double decodeWidth;
  final Widget fallback;

  @override
  Widget build(BuildContext context) => Image.file(
    File(path),
    width: width,
    height: height,
    // Width only: giving both would squash photos that are not square.
    cacheWidth: (decodeWidth * MediaQuery.devicePixelRatioOf(context)).round(),
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
    fit: BoxFit.cover,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => fallback,
  );
}
