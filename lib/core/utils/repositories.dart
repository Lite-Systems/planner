final _name = RegExp(r'^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._-]+$');
final _prefix = RegExp(r'^(https?://)?(www\.)?github\.com/|^git@github\.com:');

/// GitHub repositories typed or pasted by the user, as `owner/name`. Accepts
/// links as well. Null when a part is neither.
List<String>? parseRepositories(String text) {
  final found = <String>{};
  for (final part in text.split(RegExp(r'[\s,،;]+'))) {
    if (part.isEmpty) continue;
    var name = part.replaceFirst(_prefix, '');
    // A link to a page inside the repository names it in its first two parts.
    if (name != part) name = name.split('/').take(2).join('/');
    if (name.endsWith('.git')) name = name.substring(0, name.length - 4);
    if (!_name.hasMatch(name)) return null;
    found.add(name);
  }
  return found.toList();
}
