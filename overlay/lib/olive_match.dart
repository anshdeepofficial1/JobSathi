/// Applicant-side comparison, not a hiring decision. Unknown requirements stay
/// unknown; no score or eligibility guarantee is inferred from incomplete data.
enum MatchState { aligned, review, missing }

class MatchCheck {
  final String title, evidence, guidance;
  final MatchState state;
  const MatchCheck(this.title, this.evidence, this.guidance, this.state);
}

String _value(Map<String, dynamic> profile, String key) =>
    (profile[key] ?? '').toString().trim();

bool _term(String text, String term) => RegExp(
  r'(^|[^a-z0-9])' + RegExp.escape(term) + r'([^a-z0-9]|$)',
  caseSensitive: false,
).hasMatch(text);

/// Strict ISO date parsing: DateTime.tryParse alone normalizes invalid dates.
DateTime? _date(String text) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return null;
  final d = DateTime.tryParse(text);
  if (d == null || d.toIso8601String().substring(0, 10) != text) return null;
  return d;
}

int ageOn(DateTime dob, DateTime cutoff) =>
    cutoff.year - dob.year -
    ((cutoff.month < dob.month ||
      (cutoff.month == dob.month && cutoff.day < dob.day)) ? 1 : 0);

List<MatchCheck> compareVacancy(
  Map<String, dynamic> profile,
  Map<String, String> requirements, {
  required String summary,
  required bool government,
}) {
  final checks = <MatchCheck>[];
  final age = (requirements['Age requirement'] ?? '').trim();
  final dob = _date(_value(profile, 'Date of birth'));
  if (age.isEmpty) {
    checks.add(const MatchCheck('Age', '', 'No age rule found in the listing.', MatchState.missing));
  } else if (dob == null) {
    checks.add(MatchCheck('Age', age, 'Add a valid date of birth to your profile.', MatchState.missing));
  } else {
    // Only evaluate an explicitly labelled cutoff date; never assume today,
    // a closing date, or a reservation relaxation applies.
    final cutoffText = RegExp(r'(?:as\s+on|as\s+of|cut[- ]?off(?:\s+date)?\s*[: ]*)\s*(\d{4}-\d{2}-\d{2})\b', caseSensitive: false).allMatches(age).toList();
    final range = RegExp(r'\b(\d{1,2})\s*(?:-|–|—|to)\s*(\d{1,2})\s*years?\b', caseSensitive: false).allMatches(age).toList();
    final cutoff = cutoffText.length == 1 ? _date(cutoffText.single.group(1)!) : null;
    if (cutoff == null || range.length != 1 || cutoff.isBefore(dob)) {
      checks.add(MatchCheck('Age', age, 'Confirm the exact cutoff date and age bounds in the official notice.', MatchState.review));
    } else {
      final lower = int.parse(range.single.group(1)!);
      final upper = int.parse(range.single.group(2)!);
      final years = ageOn(dob, cutoff);
      final complex = RegExp(r'\b(?:relaxation|category|SC|ST|OBC|EWS|PwBD|postwise|post-wise)\b', caseSensitive: false).hasMatch(age) || (requirements['SC age relaxation'] ?? '').isNotEmpty;
      final inside = lower <= upper && years >= lower && years <= upper;
      checks.add(MatchCheck('Age', age, 'Age on ${cutoffText.single.group(1)}: $years. ${inside ? 'Within the displayed range.' : 'Outside the displayed range; check applicable exceptions.'} ${government ? 'Verify post-specific rules and any relaxation.' : 'Confirm employer rules.'}', inside && !complex && lower <= upper ? MatchState.aligned : MatchState.review));
    }
  }

  final qualification = (requirements['Qualification'] ?? '').trim();
  final education = _value(profile, 'Qualification');
  checks.add(MatchCheck('Education', qualification,
    qualification.isEmpty ? 'No education rule found.' : education.isEmpty
      ? 'Add your qualifications to compare.' : 'Your profile: $education. Check degree completion, subject, marks and equivalents against the notice.',
    qualification.isEmpty || education.isEmpty ? MatchState.missing : MatchState.review));

  final experience = (requirements['Experience'] ?? '').trim();
  final career = _value(profile, 'Experience');
  checks.add(MatchCheck('Experience', experience,
    experience.isEmpty ? 'No experience rule found.' : career.isEmpty
      ? 'Add experience or internships; confirm whether they count.' : 'Compare your documented experience with the required duration and field.',
    experience.isEmpty || career.isEmpty ? MatchState.missing : MatchState.review));

  final skills = _value(profile, 'Skills').split(RegExp(r'[,;\n]+')).map((s) => s.trim()).where((s) => s.length >= 2).toSet();
  final mentioned = skills.where((s) => _term(summary, s)).toList();
  checks.add(MatchCheck('Skill overlap', mentioned.join(', '),
    skills.isEmpty ? 'Add skills to your profile.' : mentioned.isEmpty
      ? 'No exact profile skill mentions found. Read the full listing.' : 'These saved skills occur in the listing; this does not confirm proficiency or all requirements.',
    mentioned.isEmpty ? MatchState.missing : MatchState.aligned));
  return checks;
}
