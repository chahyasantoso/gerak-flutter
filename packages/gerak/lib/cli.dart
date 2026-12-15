/// The command-line tools, for agents and people: `dart run gerak:check`, `gerak:docs` and
/// `gerak:skills`. Kept apart from `tools.dart` because these use `dart:io`.
library;

export 'src/cli/args.dart' show UsageError;
export 'src/cli/check_command.dart' show checkCommand, checkUsage;
export 'src/cli/docs_command.dart' show docsCommand, docsUsage;
export 'src/cli/skills_command.dart'
    show shippedSkillsDir, skillsCommand, skillsUsage;
export 'src/tools/docs.dart';
