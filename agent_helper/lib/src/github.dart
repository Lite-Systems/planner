import 'dart:convert';

import 'process_runner.dart';

final _repository = RegExp(
  r'^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9._-]{1,100}$',
);

bool isRepository(String text) =>
    _repository.hasMatch(text) && !text.endsWith('/.') && !text.endsWith('/..');

enum RepositoryCheck { found, notFound, signedOut, unavailable }

/// Reads GitHub through the user's own `gh`. Every call only reads. Titles and
/// names are collected, never the text of issues, pull requests or comments.
class GitHub {
  const GitHub(this.environment);
  final Map<String, String> environment;

  String? get _path => findExecutable('gh', environment);

  Future<ProcessOutcome?> _gh(List<String> arguments) async {
    final path = _path;
    if (path == null) return null;
    return runProcess(
      [path, ...arguments],
      environment: {
        ...agentEnvironment(environment),
        'GH_PROMPT_DISABLED': '1',
        'GH_NO_UPDATE_NOTIFIER': '1',
        'NO_COLOR': '1',
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Future<bool?> isSignedIn() async {
    if (_path == null) return null;
    final outcome = await _gh(['auth', 'status', '--hostname', 'github.com']);
    return outcome?.exitCode == 0;
  }

  Future<RepositoryCheck> check(String repository) async {
    if (!isRepository(repository)) return RepositoryCheck.notFound;
    final outcome = await _gh(['api', 'repos/$repository', '--jq', '.id']);
    if (outcome == null) return RepositoryCheck.unavailable;
    if (outcome.exitCode == 0) return RepositoryCheck.found;
    if (outcome.errors.contains('404')) return RepositoryCheck.notFound;
    return await isSignedIn() == true
        ? RepositoryCheck.unavailable
        : RepositoryCheck.signedOut;
  }

  /// What happened in [repository] since [since], and what is open now.
  Future<Map<String, Object?>> activity(
    String repository,
    DateTime since,
  ) async {
    if (!isRepository(repository)) {
      return {'repository': repository, 'error': 'not a repository name'};
    }
    final from = since.toUtc().toIso8601String();
    final failed = <String>[];

    Future<Object?> read(String name, List<String> arguments) async {
      final outcome = await _gh(arguments);
      if (outcome != null && outcome.exitCode == 0) {
        try {
          return jsonDecode(outcome.output);
        } on FormatException {
          // Reported below.
        }
      }
      failed.add(name);
      return null;
    }

    final (commits, open, merged, issues, runs, releases) = await (
      read('commits', [
        'api',
        'repos/$repository/commits?since=$from&per_page=30',
        '--jq',
        r'[.[] | {message: (.commit.message | split("\n")[0]), '
            r'author: .commit.author.name, date: .commit.author.date, '
            r'url: .html_url}]',
      ]),
      read('open pull requests', [
        ..._list('pr', repository, 20),
        '--state',
        'open',
        '--json',
        'number,title,isDraft,reviewDecision,statusCheckRollup,updatedAt,url',
      ]),
      read('merged pull requests', [
        ..._list('pr', repository, 15),
        '--state',
        'merged',
        '--json',
        'number,title,mergedAt,url',
      ]),
      read('issues', [
        ..._list('issue', repository, 20),
        '--state',
        'open',
        '--json',
        'number,title,labels,updatedAt,url',
      ]),
      read('workflow runs', [
        ..._list('run', repository, 10),
        '--status',
        'failure',
        '--json',
        'displayTitle,workflowName,headBranch,createdAt,url',
      ]),
      read('releases', [
        ..._list('release', repository, 1),
        '--json',
        'tagName,publishedAt',
      ]),
    ).wait;

    bool recent(Object? item, String key) {
      final date = item is Map ? DateTime.tryParse('${item[key]}') : null;
      return date != null && date.isAfter(since);
    }

    return {
      'repository': repository,
      'since': from,
      'commits': ?commits,
      if (open is List)
        'openPullRequests': [for (final pr in open) _checks(pr)],
      if (merged is List)
        'mergedPullRequests': [
          for (final pr in merged)
            if (recent(pr, 'mergedAt')) pr,
        ],
      if (issues is List)
        'openIssues': [
          for (final issue in issues)
            if (issue is Map)
              {
                ...issue,
                'labels': [
                  for (final label in issue['labels'] as List? ?? const [])
                    if (label is Map) label['name'],
                ],
              },
        ],
      if (runs is List)
        'failedWorkflowRuns': [
          for (final run in runs)
            if (recent(run, 'createdAt')) run,
        ],
      if (releases is List && releases.isNotEmpty)
        'latestRelease': releases.first,
      if (failed.isNotEmpty) 'couldNotRead': failed,
    };
  }

  static List<String> _list(String kind, String repository, int limit) => [
    kind,
    'list',
    '--repo',
    repository,
    '--limit',
    '$limit',
  ];

  /// Replaces the long list of checks with a count of each outcome.
  static Object? _checks(Object? pr) {
    if (pr is! Map) return pr;
    final counts = <String, int>{};
    for (final check in pr['statusCheckRollup'] as List? ?? const []) {
      if (check is! Map) continue;
      final outcome = '${check['conclusion'] ?? ''}'.isNotEmpty
          ? check['conclusion']
          : check['state'] ?? check['status'];
      final key = '$outcome'.toLowerCase();
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return {...pr, 'statusCheckRollup': null, 'checks': counts}
      ..remove('statusCheckRollup');
  }
}
