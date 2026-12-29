import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../models/project.dart';
import '../../models/project_task.dart';
import '../utils/currency_helper.dart';
import '../utils/invoice_totals.dart';

/// One completed task prepared for the weekly schedule report. Built on the
/// main isolate (where project names are already cached by ProjectProvider).
class WeeklyTaskEntry {
  const WeeklyTaskEntry({required this.task, required this.projectName});
  final ProjectTask task;
  final String projectName;
}

class PdfService {
  // ── Cached assets ──────────────────────────────────────────────────────────
  // The fonts and the logo are read from the bundle once and reused for every
  // document, instead of being re-loaded on each print/share.
  static _PdfFonts? _fonts;
  static Uint8List? _logoBytes;
  static bool _logoLoaded = false;

  static Future<_PdfFonts> _loadFonts() async => _fonts ??= (
    regular: await rootBundle.load(
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    ),
    bold: await rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'),
  );

  static Future<Uint8List?> _loadLogoBytes() async {
    if (!_logoLoaded) {
      _logoLoaded = true;
      try {
        final data = await rootBundle.load('assets/images/logo.png');
        _logoBytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
      } catch (_) {
        // Fallback if logo not found.
        _logoBytes = null;
      }
    }
    return _logoBytes;
  }

  Future<void> printProjectInvoice(
    Project project,
    List<ProjectTask> tasks,
    Locale locale, {
    required String currency,
    required MoneyConverter convert,
    bool showHourCost = true,
    bool showTaskType = true,
    bool showTaskTime = true,
    bool showSubtasks = true,
    String? documentName,
    void Function(bool generating)? onGenerating,
  }) async {
    final bytes = await _generateBytes(
      project,
      tasks,
      locale,
      currency: currency,
      convert: convert,
      showHourCost: showHourCost,
      showTaskType: showTaskType,
      showTaskTime: showTaskTime,
      showSubtasks: showSubtasks,
      onGenerating: onGenerating,
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => bytes,
      name: _safeFileName(documentName ?? 'Invoice_${project.name}'),
    );
  }

  Future<void> shareProjectInvoice(
    Project project,
    List<ProjectTask> tasks,
    Locale locale, {
    required String currency,
    required MoneyConverter convert,
    bool showHourCost = true,
    bool showTaskType = true,
    bool showTaskTime = true,
    bool showSubtasks = true,
    String? documentName,
    Rect? sharePositionOrigin,
    void Function(bool generating)? onGenerating,
  }) async {
    final bytes = await _generateBytes(
      project,
      tasks,
      locale,
      currency: currency,
      convert: convert,
      showHourCost: showHourCost,
      showTaskType: showTaskType,
      showTaskTime: showTaskTime,
      showSubtasks: showSubtasks,
      onGenerating: onGenerating,
    );

    final output = await getTemporaryDirectory();
    final prefix = _safeFileName(documentName ?? 'Invoice_${project.name}');
    final fileName = "${prefix}_${DateTime.now().millisecondsSinceEpoch}.pdf";
    final file = File("${output.path}/$fileName");
    await _writePdf(file, bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'invoiceShareText'.tr(namedArgs: {'name': project.name}),
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

  String _safeFileName(String value) {
    final cleaned = value.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return cleaned.isEmpty
        ? 'invoice'
        : cleaned.substring(0, math.min(cleaned.length, 80));
  }

  Future<void> _writePdf(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
  }

  /// Resolves every localized label on the main isolate (where the translation
  /// context lives) so the render isolate only ever sees plain strings.
  Map<String, String> _resolveLabels() => {
    'draft': 'draft'.tr(),
    'projectCustomer': 'projectCustomer'.tr(),
    'createdAt': 'createdAt'.tr(),
    'projectSummary': 'projectSummary'.tr(),
    'status': 'status'.tr(),
    'totalCost': 'totalCost'.tr(),
    'completionRate': 'completionRate'.tr(),
    'tasksCount': 'tasksCount'.tr(),
    'totalPaid': 'totalPaid'.tr(),
    'totalRemaining': 'totalRemaining'.tr(),
    'tasksDetails': 'tasksDetails'.tr(),
    'tasks': 'tasks'.tr(),
    'timeSpent': 'timeSpent'.tr(),
    'startDate': 'startDate'.tr(),
    'endDate': 'endDate'.tr(),
    'timerStart': 'timerStart'.tr(),
    'timerEnd': 'timerEnd'.tr(),
    'subtasksList': 'subtasksList'.tr(),
    'paid': 'paid'.tr(),
    'unpaid': 'unpaid'.tr(),
    'page': 'page'.tr(),
    'of': 'of'.tr(),
  };

  /// Loads the cached assets, packages the request as plain data and renders
  /// the PDF on a background isolate so the UI thread stays responsive.
  Future<Uint8List> _generateBytes(
    Project project,
    List<ProjectTask> tasks,
    Locale locale, {
    required String currency,
    required MoneyConverter convert,
    required bool showHourCost,
    required bool showTaskType,
    required bool showTaskTime,
    bool showSubtasks = true,
    bool isDraft = false,
    void Function(bool generating)? onGenerating,
  }) async {
    final fonts = await _loadFonts();
    final logoBytes = await _loadLogoBytes();

    final job = _PdfJob(
      project: project,
      tasks: tasks,
      isArabic: locale.languageCode == 'ar',
      // Totalled here because the converter cannot cross into the isolate.
      totals: TaskTotals.of(
        tasks,
        fallbackCurrency: currency,
        convert: convert,
      ),
      showHourCost: showHourCost,
      showTaskType: showTaskType,
      showTaskTime: showTaskTime,
      showSubtasks: showSubtasks,
      isDraft: isDraft,
      labels: _resolveLabels(),
      projectStatusLabel: project.status.tr(),
      taskTypeLabels: {for (final t in tasks) t.type: t.type.tr()},
      fonts: fonts,
      logoBytes: logoBytes,
    );

    onGenerating?.call(true);
    try {
      return await compute(_renderProjectPdf, job);
    } finally {
      onGenerating?.call(false);
    }
  }

  /// Save PDF to a specific file path
  Future<File> saveProjectInvoiceToFile(
    Project project,
    List<ProjectTask> tasks,
    Locale locale,
    String filePath, {
    required String currency,
    required MoneyConverter convert,
    bool showHourCost = true,
    bool showTaskType = true,
    bool showTaskTime = true,
    bool showSubtasks = true,
    bool isDraft = false,
    void Function(bool generating)? onGenerating,
  }) async {
    final bytes = await _generateBytes(
      project,
      tasks,
      locale,
      currency: currency,
      convert: convert,
      showHourCost: showHourCost,
      showTaskType: showTaskType,
      showTaskTime: showTaskTime,
      showSubtasks: showSubtasks,
      isDraft: isDraft,
      onGenerating: onGenerating,
    );

    final file = File(filePath);
    await _writePdf(file, bytes);
    return file;
  }

  /// Preview PDF before printing with custom settings
  Future<void> previewProjectInvoice(
    Project project,
    List<ProjectTask> tasks,
    Locale locale, {
    required String currency,
    required MoneyConverter convert,
    bool showHourCost = true,
    bool showTaskType = true,
    bool showTaskTime = true,
    bool showSubtasks = true,
    bool isDraft = false,
    void Function(bool generating)? onGenerating,
  }) async {
    final bytes = await _generateBytes(
      project,
      tasks,
      locale,
      currency: currency,
      convert: convert,
      showHourCost: showHourCost,
      showTaskType: showTaskType,
      showTaskTime: showTaskTime,
      showSubtasks: showSubtasks,
      isDraft: isDraft,
      onGenerating: onGenerating,
    );

    await Printing.sharePdf(
      bytes: bytes,
      filename:
          'Invoice_${project.name}_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
    );
  }

  /// Get PDF bytes for custom handling
  Future<List<int>> getProjectInvoiceBytes(
    Project project,
    List<ProjectTask> tasks,
    Locale locale, {
    required String currency,
    required MoneyConverter convert,
    bool showHourCost = true,
    bool showTaskType = true,
    bool showTaskTime = true,
    bool showSubtasks = true,
    bool isDraft = false,
    void Function(bool generating)? onGenerating,
  }) {
    return _generateBytes(
      project,
      tasks,
      locale,
      currency: currency,
      convert: convert,
      showHourCost: showHourCost,
      showTaskType: showTaskType,
      showTaskTime: showTaskTime,
      showSubtasks: showSubtasks,
      isDraft: isDraft,
      onGenerating: onGenerating,
    );
  }

  // ── Weekly schedule report ─────────────────────────────────────────────────
  // A print-ready PDF listing every task completed during a week (Monday to
  // Sunday), grouped by day. Lets the user archive a printable copy of the
  // week's work without opening the print dialog per project.

  /// Open the system print dialog with the week's completed-task schedule.
  Future<void> printWeeklyTasksReport({
    required List<WeeklyTaskEntry> entries,
    required DateTime weekStart,
    required Locale locale,
    String? documentName,
    void Function(bool generating)? onGenerating,
  }) async {
    final bytes = await _generateWeeklyBytes(
      entries: entries,
      weekStart: weekStart,
      locale: locale,
      onGenerating: onGenerating,
    );
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => bytes,
      name: _safeFileName(documentName ?? 'Weekly_Schedule'),
    );
  }

  /// Generate the weekly schedule PDF and open the system share sheet.
  Future<void> shareWeeklyTasksReport({
    required List<WeeklyTaskEntry> entries,
    required DateTime weekStart,
    required Locale locale,
    String? documentName,
    Rect? sharePositionOrigin,
    void Function(bool generating)? onGenerating,
  }) async {
    final bytes = await _generateWeeklyBytes(
      entries: entries,
      weekStart: weekStart,
      locale: locale,
      onGenerating: onGenerating,
    );

    final output = await getTemporaryDirectory();
    final prefix = _safeFileName(documentName ?? 'Weekly_Schedule');
    final fileName = "${prefix}_${DateTime.now().millisecondsSinceEpoch}.pdf";
    final file = File("${output.path}/$fileName");
    await _writePdf(file, bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'weeklyReportShareText'.tr(),
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

  /// Localized labels resolved on the main isolate for the render isolate.
  Map<String, String> _resolveWeeklyLabels() => {
    'weeklySchedule': 'weeklySchedule'.tr(),
    'createdAt': 'createdAt'.tr(),
    'projectLabel': 'projectLabel'.tr(),
    'tasks': 'tasks'.tr(),
    'cost': 'cost'.tr(),
    'tasksCount': 'tasksCount'.tr(),
    'timeSpent': 'timeSpent'.tr(),
    'totalTrackedTime': 'totalTrackedTime'.tr(),
    'completedTasks': 'completedTasks'.tr(),
    'noTasksOfDay': 'noTasksOfDay'.tr(),
    'paid': 'paid'.tr(),
    'unpaid': 'unpaid'.tr(),
    'page': 'page'.tr(),
    'of': 'of'.tr(),
  };

  Future<Uint8List> _generateWeeklyBytes({
    required List<WeeklyTaskEntry> entries,
    required DateTime weekStart,
    required Locale locale,
    void Function(bool generating)? onGenerating,
  }) async {
    final fonts = await _loadFonts();
    final logoBytes = await _loadLogoBytes();
    final isArabic = locale.languageCode == 'ar';
    final languageCode = locale.languageCode;

    // Normalize the start to Monday of that week.
    final monday = weekStartOf(weekStart);    // Day names must be resolved here: intl symbol data is loaded on the
    // main isolate, not in the compute isolate.
    final dayNames = <int, String>{
      for (var i = 0; i < 7; i++)
        i: DateFormat('EEEE', languageCode).format(
          monday.add(Duration(days: i)),
        ),
    };

    // Group completed tasks under their day of the week. A task counts toward
    // the day it finished on (timer end, else end date, else its start date).
    final groups = List<List<_WeekTaskRow>>.generate(7, (_) => []);
    var totalTime = 0;
    for (final entry in entries) {
      final task = entry.task;
      final doneOn = task.timerEndAt ?? task.endDate ?? task.startDate;
      final dayIndex = doneOn.difference(monday).inDays.clamp(0, 6);
      totalTime += task.timeSpentInSeconds;
      groups[dayIndex].add(_WeekTaskRow(
        name: task.name,
        project: entry.projectName,
        timeSpent: _formatSeconds(task.timeSpentInSeconds),
        costLabel: task.cost > 0 ? '${task.cost} ${task.currency}' : '',
        isPaid: task.isPaid,
        doneAt: DateFormat('HH:mm', 'en').format(doneOn),
      ));
    }

    final job = _WeeklyPdfJob(
      days: [
        for (var i = 0; i < 7; i++)
          _WeekDayGroup(
            dayLabel: dayNames[i]!,
            dateLabel: DateFormat('yyyy-MM-dd', 'en').format(
              monday.add(Duration(days: i)),
            ),
            rows: groups[i],
          ),
      ],
      isArabic: isArabic,
      labels: _resolveWeeklyLabels(),
      totalTimeLabel: _formatSeconds(totalTime),
      fonts: fonts,
      logoBytes: logoBytes,
    );

    onGenerating?.call(true);
    try {
      return await compute(_renderWeeklyPdf, job);
    } finally {
      onGenerating?.call(false);
    }
  }

  /// Monday of the week containing [date], used by the weekly report builder
  /// and by callers that need the same window when filtering tasks.
  static DateTime weekStartOf(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final offset = (day.weekday - DateTime.monday) % 7;
    return day.subtract(Duration(days: offset));
  }
}

// ── Look of the documents ────────────────────────────────────────────────────

typedef _PdfFonts = ({ByteData regular, ByteData bold});

/// IBM Plex Sans Arabic, as in the app. It has the joined Arabic letters that
/// the PDF package asks for.
pw.ThemeData _theme(_PdfFonts fonts, {required bool isArabic}) {
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(_withLineHeight(fonts.regular)),
    bold: pw.Font.ttf(_withLineHeight(fonts.bold)),
  );
  return theme.copyWith(
    defaultTextStyle: theme.defaultTextStyle.copyWith(
      color: _Ink.text,
      // The package leaves out the kerning after letters such as ر and ز,
      // whose tails then reach into the space before the next word.
      wordSpacing: isArabic ? 1.6 : null,
    ),
  );
}

/// A copy of [font] with lines 1.12 times the text size. The package has no
/// setting for it and takes the font's own height, which is made for screens
/// and spreads a report over more pages.
ByteData _withLineHeight(ByteData font) {
  final copy = ByteData.sublistView(
    Uint8List.fromList(Uint8List.sublistView(font)),
  );
  int table(String name) {
    for (var i = 12; i < 12 + copy.getUint16(4) * 16; i += 16) {
      if (String.fromCharCodes(Uint8List.sublistView(copy, i, i + 4)) == name) {
        return copy.getUint32(i + 8);
      }
    }
    throw StateError('No $name table in the font');
  }

  final unitsPerEm = copy.getUint16(table('head') + 18);
  return copy
    ..setInt16(table('hhea') + 4, (unitsPerEm * .88).round())
    ..setInt16(table('hhea') + 6, (unitsPerEm * -.24).round());
}

/// The light colours of `AppColors`, which the render isolate cannot resolve.
abstract final class _Ink {
  static const text = PdfColor.fromInt(0xFF12292D);
  static const muted = PdfColor.fromInt(0xFF526569);
  static const teal = PdfColor.fromInt(0xFF17565F);
  static const tint = PdfColor.fromInt(0xFFDCEBED);
  static const panel = PdfColor.fromInt(0xFFF1F6F6);
  static const elevated = PdfColor.fromInt(0xFFE3ECEE);
  static const outline = PdfColor.fromInt(0xFFD9E4E5);
  static const control = PdfColor.fromInt(0xFF7B9196);

  /// Money received and finished subtasks.
  static const success = PdfColor.fromInt(0xFF1A754B);
  static const successTint = PdfColor.fromInt(0xFFE6F2EC);
}

// ── Weekly report isolate-side rendering ─────────────────────────────────────

/// Plain payload for [_renderWeeklyPdf]. Only strings, byte caches and rows.
class _WeeklyPdfJob {
  const _WeeklyPdfJob({
    required this.days,
    required this.isArabic,
    required this.labels,
    required this.totalTimeLabel,
    required this.fonts,
    required this.logoBytes,
  });

  final List<_WeekDayGroup> days;
  final bool isArabic;
  final Map<String, String> labels;
  final String totalTimeLabel;
  final _PdfFonts fonts;
  final Uint8List? logoBytes;

  String label(String key) => labels[key] ?? key;
}

class _WeekDayGroup {
  const _WeekDayGroup({
    required this.dayLabel,
    required this.dateLabel,
    required this.rows,
  });

  final String dayLabel;
  final String dateLabel;
  final List<_WeekTaskRow> rows;
}

class _WeekTaskRow {
  const _WeekTaskRow({
    required this.name,
    required this.project,
    required this.timeSpent,
    required this.costLabel,
    required this.isPaid,
    required this.doneAt,
  });

  final String name;
  final String project;
  final String timeSpent;
  final String costLabel;
  final bool isPaid;
  final String doneAt;
}

Future<Uint8List> _renderWeeklyPdf(_WeeklyPdfJob job) async {
  final pdf = pw.Document();
  final theme = _theme(job.fonts, isArabic: job.isArabic);
  final totalTasks = job.days.fold<int>(
    0,
    (sum, day) => sum + day.rows.length,
  );

  pw.MemoryImage? logoImage;
  if (job.logoBytes != null) {
    logoImage = pw.MemoryImage(job.logoBytes!);
  }

  pdf.addPage(
    pw.MultiPage(
      theme: theme,
      textDirection: job.isArabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(56.69),
      header: (context) => _buildWeeklyHeader(job, logoImage, totalTasks),
      footer: (context) => _buildWeeklyFooter(context, job),
      build: (context) => [
        pw.SizedBox(height: 10),
        _buildWeeklySummary(job, totalTasks),
        pw.SizedBox(height: 16),
        ...job.days.map((day) => _buildWeekDaySection(job, day)),
      ],
    ),
  );

  return pdf.save();
}

pw.Widget _buildWeeklyHeader(
  _WeeklyPdfJob job,
  pw.MemoryImage? logoImage,
  int totalTasks,
) {
  return pw.Container(
    decoration: const pw.BoxDecoration(
      border: pw.Border(
        bottom: pw.BorderSide(color: _Ink.teal, width: 2),
      ),
    ),
    padding: const pw.EdgeInsets.only(bottom: 10),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (logoImage != null) pw.Container(height: 50, width: 50, child: pw.Image(logoImage)),
        pw.Expanded(
          child: pw.Column(
            children: [
              pw.Text(
                job.label('weeklySchedule'),
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: _Ink.teal,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                '${job.label('completedTasks')}: $totalTasks',
                style: const pw.TextStyle(
                  fontSize: 11,
                  color: _Ink.muted,
                ),
              ),
            ],
          ),
        ),
        pw.Container(
          width: 100,
          child: pw.Column(
            crossAxisAlignment: job.isArabic
                ? pw.CrossAxisAlignment.start
                : pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                job.label('createdAt'),
                style: pw.TextStyle(
                  fontSize: 8,
                  color: _Ink.muted,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                DateFormat('yyyy-MM-dd').format(DateTime.now()),
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: _Ink.text,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

pw.Widget _buildWeeklySummary(_WeeklyPdfJob job, int totalTasks) {
  return pw.Container(
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _Ink.outline, width: 1),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
    ),
    padding: const pw.EdgeInsets.all(12),
    child: pw.Table(
      border: pw.TableBorder.all(color: _Ink.outline, width: 0.5),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _Ink.tint),
          children: [
            _buildSummaryHeaderCell(job.label('completedTasks')),
            _buildSummaryHeaderCell(job.label('totalTrackedTime')),
          ],
        ),
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.white),
          children: [
            _buildSummaryDataCell('$totalTasks'),
            _buildSummaryDataCell(job.totalTimeLabel),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _buildWeekHeaderCell(String text) {
  return pw.Padding(
    padding: const pw.EdgeInsets.all(6),
    child: pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: pw.FontWeight.bold,
        color: _Ink.muted,
      ),
      textAlign: pw.TextAlign.center,
    ),
  );
}

pw.Widget _buildWeekBodyCell(String text) {
  return pw.Padding(
    padding: const pw.EdgeInsets.all(6),
    child: pw.Text(
      text.isNotEmpty ? text : '-',
      style: const pw.TextStyle(fontSize: 9, color: _Ink.text),
      textAlign: pw.TextAlign.center,
    ),
  );
}

pw.Widget _buildWeeklyFooter(pw.Context context, _WeeklyPdfJob job) {
  return pw.Container(
    decoration: const pw.BoxDecoration(
      border: pw.Border(
        top: pw.BorderSide(color: _Ink.teal, width: 1.5),
      ),
    ),
    padding: const pw.EdgeInsets.only(top: 8),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Column(
          crossAxisAlignment: job.isArabic
              ? pw.CrossAxisAlignment.end
              : pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Generated by Smart Planner',
              style: pw.TextStyle(
                color: _Ink.muted,
                fontSize: 7,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
              style: const pw.TextStyle(color: _Ink.muted, fontSize: 6),
            ),
          ],
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: pw.BoxDecoration(
            color: _Ink.teal,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
          ),
          child: pw.Text(
            '${job.label('page')} ${context.pageNumber} ${job.label('of')} ${context.pagesCount}',
            style: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
            ),
          ),
        ),
        pw.Text(
          'Smart Planner · smartplanner.app',
          style: const pw.TextStyle(color: _Ink.muted, fontSize: 7),
        ),
      ],
    ),
  );
}

pw.Widget _buildWeekDaySection(_WeeklyPdfJob job, _WeekDayGroup day) {
  final rows = day.rows;
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 14),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: const pw.BoxDecoration(
            color: _Ink.panel,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                day.dayLabel,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: _Ink.teal,
                ),
              ),
              pw.Text(
                day.dateLabel,
                style: const pw.TextStyle(fontSize: 9, color: _Ink.muted),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 6),
        if (rows.isEmpty)
          pw.Text(
            job.label('noTasksOfDay'),
            style: const pw.TextStyle(fontSize: 9, color: _Ink.muted),
          )
        else
          pw.Table(
            border: pw.TableBorder.all(color: _Ink.outline, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1.6),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _Ink.elevated),
                children: [
                  _buildWeekHeaderCell(job.label('tasks')),
                  _buildWeekHeaderCell(job.label('projectLabel')),
                  _buildWeekHeaderCell(job.label('timeSpent')),
                  _buildWeekHeaderCell(job.label('cost')),
                ],
              ),
              ...rows.map(
                (row) => pw.TableRow(
                  children: [
                    _buildWeekBodyCell(row.name),
                    _buildWeekBodyCell(row.project),
                    _buildWeekBodyCell(row.timeSpent),
                    _buildWeekBodyCell(row.costLabel),
                  ],
                ),
              ),
            ],
          ),
      ],
    ),
  );
}


// ── Isolate-side rendering ────────────────────────────────────────────────────
// Everything below runs in the background isolate: it only touches plain data
// (models + strings + cached byte arrays) and never `rootBundle`/`BuildContext`.

/// Plain request payload for [_renderProjectPdf].
class _PdfJob {
  const _PdfJob({
    required this.project,
    required this.tasks,
    required this.isArabic,
    required this.totals,
    required this.showHourCost,
    required this.showTaskType,
    required this.showTaskTime,
    required this.showSubtasks,
    required this.isDraft,
    required this.labels,
    required this.projectStatusLabel,
    required this.taskTypeLabels,
    required this.fonts,
    required this.logoBytes,
  });

  final Project project;
  final List<ProjectTask> tasks;
  final bool isArabic;
  final TaskTotals totals;
  final bool showHourCost;
  final bool showTaskType;
  final bool showTaskTime;
  final bool showSubtasks;
  final bool isDraft;
  final Map<String, String> labels;
  final String projectStatusLabel;
  final Map<String, String> taskTypeLabels;
  final _PdfFonts fonts;
  final Uint8List? logoBytes;

  String label(String key) => labels[key] ?? key;
}

Future<Uint8List> _renderProjectPdf(_PdfJob job) async {
  final pdf = pw.Document();
  final isArabic = job.isArabic;

  final theme = _theme(job.fonts, isArabic: job.isArabic);

  // Load logo
  pw.MemoryImage? logoImage;
  if (job.logoBytes != null) {
    logoImage = pw.MemoryImage(job.logoBytes!);
  }

  pdf.addPage(
    pw.MultiPage(
      theme: theme,
      textDirection: isArabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      pageFormat: PdfPageFormat.a4,
      // Optimized margins for printing (20mm on all sides)
      margin: const pw.EdgeInsets.all(56.69), // 20mm in points
      header: (context) => _buildHeader(job, logoImage, isArabic),
      footer: (context) => _buildFooter(context, job, isArabic),
      build: (context) => [
        // Add watermark for draft versions
        if (job.isDraft) _buildWatermark(job, isArabic),
        pw.SizedBox(height: 10),
        _buildProjectSummary(job, isArabic),
        pw.SizedBox(height: 20),
        _buildTaskDetailsSection(job, isArabic),
      ],
    ),
  );

  return pdf.save();
}

pw.Widget _buildWatermark(_PdfJob job, bool isArabic) {
  return pw.Transform.rotate(
    angle: -0.5, // Diagonal watermark
    child: pw.Center(
      child: pw.Opacity(
        opacity: 0.1,
        child: pw.Text(
          job.label('draft'),
          style: pw.TextStyle(
            fontSize: 80,
            fontWeight: pw.FontWeight.bold,
            color: _Ink.muted,
          ),
        ),
      ),
    ),
  );
}

pw.Widget _buildHeader(
  _PdfJob job,
  pw.MemoryImage? logoImage,
  bool isArabic,
) {
  final project = job.project;
  return pw.Container(
    decoration: const pw.BoxDecoration(
      border: pw.Border(
        bottom: pw.BorderSide(color: _Ink.teal, width: 2),
      ),
    ),
    padding: const pw.EdgeInsets.only(bottom: 10),
    child: pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Logo section
            if (logoImage != null)
              pw.Container(height: 50, width: 50, child: pw.Image(logoImage)),
            // Project info section
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    project.name,
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: _Ink.teal,
                    ),
                    textAlign: pw.TextAlign.center,
                  ),
                  if (project.customer != null &&
                      project.customer!.isNotEmpty) ...[
                    pw.SizedBox(height: 4),
                    pw.Text(
                      '${job.label('projectCustomer')}: ${project.customer}',
                      style: const pw.TextStyle(
                        fontSize: 11,
                        color: _Ink.muted,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ],
                  pw.SizedBox(height: 4),
                  pw.Text(
                    project.description,
                    style: const pw.TextStyle(
                      fontSize: 11,
                      color: _Ink.muted,
                    ),
                    textAlign: pw.TextAlign.center,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
            // Date section
            pw.Container(
              width: 100,
              child: pw.Column(
                crossAxisAlignment: isArabic
                    ? pw.CrossAxisAlignment.start
                    : pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    job.label('createdAt'),
                    style: pw.TextStyle(
                      fontSize: 8,
                      color: _Ink.muted,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    DateFormat('yyyy-MM-dd').format(DateTime.now()),
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: _Ink.text,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _buildProjectSummary(_PdfJob job, bool isArabic) {
  final tasks = job.tasks;
  final currency = job.totals.currency;
  final totalCost = job.totals.cost;
  final totalPaid = job.totals.paid;
  final totalRemaining = job.totals.remaining;
  final completedTasks = tasks.where((t) => t.isCompleted).length;
  final completionRate = tasks.isEmpty
      ? 0.0
      : (completedTasks / tasks.length) * 100;

  return pw.Container(
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _Ink.outline, width: 1),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
    ),
    padding: const pw.EdgeInsets.all(12),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          children: [
            pw.Container(
              width: 4,
              height: 18,
              decoration: const pw.BoxDecoration(
                color: _Ink.teal,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              job.label('projectSummary'),
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: _Ink.teal,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        // Main info table - using print-friendly colors
        pw.Table(
          border: pw.TableBorder.all(color: _Ink.outline, width: 0.5),
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(
                color: _Ink.tint,
              ),
              children: isArabic
                  ? [
                      _buildSummaryHeaderCell(job.label('status')),
                      _buildSummaryHeaderCell(job.label('totalCost')),
                      _buildSummaryHeaderCell(job.label('completionRate')),
                      _buildSummaryHeaderCell(job.label('tasksCount')),
                    ]
                  : [
                      _buildSummaryHeaderCell(job.label('tasksCount')),
                      _buildSummaryHeaderCell(job.label('completionRate')),
                      _buildSummaryHeaderCell(job.label('totalCost')),
                      _buildSummaryHeaderCell(job.label('status')),
                    ],
            ),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.white),
              children: isArabic
                  ? [
                      _buildSummaryDataCell(job.projectStatusLabel),
                      _buildSummaryDataCell(
                        '$currency ${totalCost.toStringAsFixed(2)}',
                      ),
                      _buildSummaryDataCell(
                        '${completionRate.toStringAsFixed(1)}%',
                      ),
                      _buildSummaryDataCell(tasks.length.toString()),
                    ]
                  : [
                      _buildSummaryDataCell(tasks.length.toString()),
                      _buildSummaryDataCell(
                        '${completionRate.toStringAsFixed(1)}%',
                      ),
                      _buildSummaryDataCell(
                        '$currency ${totalCost.toStringAsFixed(2)}',
                      ),
                      _buildSummaryDataCell(job.projectStatusLabel),
                    ],
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        // Payment info table - using print-friendly colors
        pw.Table(
          border: pw.TableBorder.all(color: _Ink.outline, width: 0.5),
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(
                color: _Ink.elevated,
              ),
              children: isArabic
                  ? [
                      _buildSummaryHeaderCell(job.label('totalPaid')),
                      _buildSummaryHeaderCell(job.label('totalRemaining')),
                    ]
                  : [
                      _buildSummaryHeaderCell(job.label('totalRemaining')),
                      _buildSummaryHeaderCell(job.label('totalPaid')),
                    ],
            ),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.white),
              children: isArabic
                  ? [
                      _buildSummaryDataCell(
                        '$currency ${totalPaid.toStringAsFixed(2)}',
                      ),
                      _buildSummaryDataCell(
                        '$currency ${totalRemaining.toStringAsFixed(2)}',
                      ),
                    ]
                  : [
                      _buildSummaryDataCell(
                        '$currency ${totalRemaining.toStringAsFixed(2)}',
                      ),
                      _buildSummaryDataCell(
                        '$currency ${totalPaid.toStringAsFixed(2)}',
                      ),
                    ],
            ),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _buildSummaryHeaderCell(String text) {
  return pw.Padding(
    padding: const pw.EdgeInsets.all(6),
    child: pw.Center(
      child: pw.Text(
        text,
        style: pw.TextStyle(
          color: _Ink.muted,
          fontWeight: pw.FontWeight.bold,
          fontSize: 10,
        ),
      ),
    ),
  );
}

pw.Widget _buildSummaryDataCell(String text) {
  return pw.Padding(
    padding: const pw.EdgeInsets.all(6),
    child: pw.Center(
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
          color: _Ink.text,
        ),
      ),
    ),
  );
}

pw.Widget _buildTaskDetailsSection(_PdfJob job, bool isArabic) {
  final tasks = job.tasks;
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Row(
        children: [
          pw.Container(
            width: 4,
            height: 18,
            decoration: const pw.BoxDecoration(
              color: _Ink.teal,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Text(
            job.label('tasksDetails'),
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: _Ink.teal,
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 2,
            ),
            decoration: pw.BoxDecoration(
              color: _Ink.elevated,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
            ),
            child: pw.Text(
              '${tasks.length} ${job.label('tasks')}',
              style: const pw.TextStyle(
                fontSize: 9,
                color: _Ink.muted,
              ),
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 12),
      ...tasks.map((task) => _buildTaskCard(job, task, isArabic)),
    ],
  );
}

pw.Widget _buildTaskCard(_PdfJob job, ProjectTask task, bool isArabic) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 15),
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _Ink.outline, width: 1),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              task.name,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            if (job.showHourCost)
              _buildPriceLabel(
                task.cost,
                CurrencyHelper.normalize(task.currency),
                task.isPaid,
              ),
          ],
        ),
        pw.SizedBox(height: 4),
        if (job.showTaskType)
          pw.Row(
            children: [
              _buildPaymentStatus(job, task.isPaid),
              pw.SizedBox(width: 4),
              _buildTaskBadge(job, task.type),
            ],
          ),
        if (job.showTaskTime) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            '${job.label('timeSpent')}: ${_formatSeconds(task.timeSpentInSeconds)}',
            style: const pw.TextStyle(fontSize: 9, color: _Ink.text),
          ),
        ],
        pw.SizedBox(height: 4),
        pw.Text(
          task.details,
          style: const pw.TextStyle(fontSize: 9, color: _Ink.muted),
        ),
        pw.SizedBox(height: 4),
        if (job.showTaskTime)
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _buildDates('yyyy-MM-dd', [
                (job.label('startDate'), task.startDate),
                if (task.endDate case final end?) (job.label('endDate'), end),
              ]),
              if (task.timerStartAt case final start?)
                _buildDates('yyyy-MM-dd HH:mm', [
                  (job.label('timerStart'), start),
                  if (task.timerEndAt case final end?)
                    (job.label('timerEnd'), end),
                ]),
            ],
          ),
        if (job.showSubtasks && task.subTasks.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Divider(thickness: 0.5, color: _Ink.outline),
          pw.SizedBox(height: 5),
          pw.Text(
            '${job.label('subtasksList')} (${task.subTasks.where((s) => s['isDone'] == true || s['isDone'] == 1).length}/${task.subTasks.length})',
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 5),
          ...task.subTasks.map((st) => _buildSubtaskItem(st)),
        ],
      ],
    ),
  );
}

pw.Widget _buildPriceLabel(double amount, String currency, bool isPaid) {
  return pw.Row(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: pw.BoxDecoration(
          color: isPaid ? _Ink.successTint : _Ink.panel,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          border: pw.Border.all(
            color: isPaid ? _Ink.success : _Ink.control,
            width: 0.5,
          ),
        ),
        child: pw.Text(
          '$amount $currency',
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: isPaid ? _Ink.success : _Ink.text,
          ),
        ),
      ),
    ],
  );
}

pw.Widget _buildSubtaskCheck(bool isDone) {
  return pw.Container(
    width: 7,
    height: 7,
    margin: const pw.EdgeInsets.symmetric(horizontal: 4),
    decoration: pw.BoxDecoration(
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(1.5)),
      border: pw.Border.all(
        color: isDone ? _Ink.success : _Ink.control,
        width: 0.5,
      ),
      color: isDone ? _Ink.success : null,
    ),
    child: isDone
        ? pw.Center(
            child: pw.Text(
              'v',
              style: pw.TextStyle(
                fontSize: 5,
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          )
        : null,
  );
}

pw.Widget _buildPaymentStatus(_PdfJob job, bool isPaid) {
  final color = isPaid ? _Ink.success : _Ink.muted;
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    decoration: pw.BoxDecoration(
      color: isPaid ? _Ink.successTint : _Ink.elevated,
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
    ),
    child: pw.Text(
      job.label(isPaid ? 'paid' : 'unpaid'),
      style: pw.TextStyle(
        fontSize: 7,
        color: color,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  );
}

pw.Widget _buildFooter(pw.Context context, _PdfJob job, bool isArabic) {
  return pw.Container(
    decoration: const pw.BoxDecoration(
      border: pw.Border(
        top: pw.BorderSide(color: _Ink.teal, width: 1.5),
      ),
    ),
    padding: const pw.EdgeInsets.only(top: 8),
    child: pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            // Left side - Generated info
            pw.Column(
              crossAxisAlignment: isArabic
                  ? pw.CrossAxisAlignment.end
                  : pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Generated by Smart Planner',
                  style: pw.TextStyle(
                    color: _Ink.muted,
                    fontSize: 7,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
                  style: const pw.TextStyle(
                    color: _Ink.muted,
                    fontSize: 6,
                  ),
                ),
              ],
            ),
            // Center - Page number
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 4,
              ),
              decoration: pw.BoxDecoration(
                color: _Ink.teal,
                borderRadius: const pw.BorderRadius.all(
                  pw.Radius.circular(3),
                ),
              ),
              child: pw.Text(
                '${job.label('page')} ${context.pageNumber} ${job.label('of')} ${context.pagesCount}',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8,
                ),
              ),
            ),
            // Right side - Contact info placeholder
            pw.Column(
              crossAxisAlignment: isArabic
                  ? pw.CrossAxisAlignment.start
                  : pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'Smart Planner',
                  style: const pw.TextStyle(
                    color: _Ink.muted,
                    fontSize: 7,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'smartplanner.app',
                  style: const pw.TextStyle(
                    color: _Ink.muted,
                    fontSize: 6,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _buildTaskBadge(_PdfJob job, String type) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: pw.BoxDecoration(
      color: PdfColors.white,
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
      border: pw.Border.all(color: _Ink.outline, width: 0.5),
    ),
    child: pw.Text(
      job.taskTypeLabels[type] ?? type,
      style: pw.TextStyle(
        fontSize: 8,
        color: _Ink.muted,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  );
}

pw.Widget _buildSubtaskItem(Map<String, dynamic> subtask) {
  final isDone = subtask['isDone'] == true || subtask['isDone'] == 1;
  final title = subtask['title']?.toString() ?? '';

  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 3),
    child: pw.Row(
      children: [
        _buildSubtaskCheck(isDone),
        pw.Expanded(
          child: pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 8,
              color: isDone ? _Ink.muted : _Ink.text,
              decoration: isDone ? pw.TextDecoration.lineThrough : null,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Dates with their labels on one line. Each date is a text of its own: inside
/// an Arabic sentence its parts would be printed in reverse order.
pw.Widget _buildDates(String pattern, List<(String, DateTime)> dates) {
  const style = pw.TextStyle(fontSize: 8, color: _Ink.muted);
  return pw.Wrap(
    spacing: 4,
    children: [
      for (final (index, (label, date)) in dates.indexed)
        pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            if (index > 0) ...[
              pw.Text('-', style: style),
              pw.SizedBox(width: 4),
            ],
            pw.Text('$label:', style: style),
            pw.SizedBox(width: 3),
            pw.Text(
              DateFormat(pattern).format(date),
              style: style,
              textDirection: pw.TextDirection.ltr,
            ),
          ],
        ),
    ],
  );
}

String _formatSeconds(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final secs = seconds % 60;

  if (hours > 0) {
    return '${hours}h ${minutes}m';
  } else if (minutes > 0) {
    return '${minutes}m ${secs}s';
  } else {
    return '${secs}s';
  }
}
