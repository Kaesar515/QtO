# Session Plan - Fix Missing suggestion_type.dart

## Understanding
The file `lib/ai/application/command_detector.dart` attempts to import `package:mind_flow/ai/domain/entities/suggestion_type.dart`, which does not exist. However, the `enum SuggestionType` is actually defined within `command_detector.dart`. This violates the layered architecture described in the `BuildGuide.md` and `architecture.md`.

## Proposed Plan
1. **Refactor Entity**: Create the missing entity file `lib/ai/domain/entities/suggestion_type.dart` and move the `SuggestionType` enum there.
2. **Clean Up Application Layer**: Update `lib/ai/application/command_detector.dart` to remove the redundant enum definition while keeping the (now valid) import.
3. **Verification**: Run `flutter analyze` to confirm the error is resolved.

## Agents to be used
- `@agency-senior-developer`: To ensure the refactoring follows best practices and the project's architectural rules.
