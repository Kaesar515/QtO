# QtO · Quick Thought Organizer

QtO is an Android notes app that can suggest tasks, events and routines from what you write.

[Google Play](https://play.google.com/store/apps/details?id=de.qtoapp.qto) · [Architecture](docs/development/Architecture.md) · [Build for Android](docs/development/BuildGuide.md) · [Test results](docs/development/Verification.md)

I started QtO to learn Flutter and find out how much I could do with a language model running on a phone. I wanted to understand how to adapt it to devices with different limits on memory, processing power and battery life.

I think much of the AI we'll use in the future will work quietly inside familiar apps. When I remember something on the way out the door, I want to write it down and get on with my day. I shouldn't have to open a chat, explain what I need or wait for an answer.

With local AI enabled, I can save a note and move on. QtO processes it in the background, and I can review the suggestions later. The model runs on the phone. I don't need an AI subscription, and my note stays on the device during processing.

## One note, four suggestions

In this example I typed a reminder about a Friday meeting with John, a presentation I needed to prepare and a habit I wanted to start. I left the title blank and made a couple of typos.

| 1 · Capture | 2 · Review | 3 · Follow through |
| :---: | :---: | :---: |
| [![Untitled note containing a meeting, preparation and a morning habit](docs/screenshots/capture.jpg)](docs/screenshots/capture.jpg) | [![Refined note with event, task, routine and label selected for review](docs/screenshots/review.jpg)](docs/screenshots/review.jpg) | [![Prepare presentation task expanded to show its source note](docs/screenshots/task.jpg)](docs/screenshots/task.jpg) |
| Save the thought as written. | Edit, accept or dismiss each suggestion. | Open the task to see why it matters. |

QtO suggested a **meeting**, a **preparation task**, a **daily routine** and a **work label**. I wrote 9 AM, but I never said when the meeting would end. QtO suggested 10 AM. That's why I kept the original note visible and made the proposed times editable.

## How I built it

Saving a note and interpreting it are separate operations. With local AI enabled, QtO queues the work so you can keep writing. You can also use notes, tasks and routines without installing a model.

```mermaid
flowchart LR
    A[Save note] --> B[(Original in SQLite)]
    B --> C[Queued job]
    C --> D[On-device model]
    D --> E[Review suggestions]
    E --> F[Apply selected actions]
```

| Engineering decision | Implementation |
| --- | --- |
| Keep capture responsive | Flutter and Riverpod handle the interface. Drift stores notes and job state in SQLite. The [note processor](lib/ai/application/ai_note_processor.dart) checks for edits before applying a result to a note. |
| Run inference locally | Dart calls a [C++ bridge](native/ai_core/) through FFI. I integrated pretrained Gemma models using LiteRT-LM. Android handles the transfer, and QtO checks model size and SHA-256 before activation. |
| Manage heat during sustained work | The [thermal policy](lib/ai/application/ai_thermal_policy.dart) uses Android device signals to defer background jobs, restrict benchmarks and pause AI work when the phone gets hot. |
| Let the user decide | The original stays available alongside the refinement. Suggestions wait for confirmation, and an accepted task retains a link to its source. |

## How I tested it

I tried different ways of asking the model to turn free-form notes into structured suggestions. I used the same notes across runs and checked whether the model preserved the original language, kept dates attached to the right tasks and returned data the app could read. [Testing approach](docs/development/ModelEvaluation.md)

Automated tests cover [responses to heat](test/ai/ai_thermal_policy_test.dart) and [queued note processing](test/ai/ai_note_processor_queue_test.dart). The October 2026 [verification run](docs/development/Verification.md) recorded **932 passing tests and 2 skipped** in both the working checkout and an isolated copy. Both produced an Android arm64 debug APK.

## Where I want to take QtO

Today, QtO asks you to review each suggestion. Eventually, I'd like it to learn on your device from what you accept, edit, dismiss or add yourself.

Take the meeting above. If you regularly change an hour to 30 minutes for meetings with John, QtO could start suggesting half an hour. If you always add a preparation task, it could offer to create that task automatically for future meetings with him.

I'd want you to decide which actions QtO can take on your behalf. Once you give it permission, it could handle those familiar decisions in the background and still ask when something is new or ambiguous.

## Privacy and setup

QtO 1.0.2 asks you to accept the Terms of Use before opening the organizer. You can read both the terms and the app privacy policy offline from Settings. Optional voice permissions remain separate. Google ML Kit recognizes text in photos on the device and may send technical usage and diagnostic data to Google.

After model installation, inference runs on the phone. QtO has no automatic cloud sync. Model downloads require a network connection. Optional system speech recognition can use an external provider with consent, and the default build has no AI report server configured. QtO does **not** encrypt its SQLite database or exported ZIP backups itself. [Security and data handling](Security.md)

For a local build, follow the [Android build guide](docs/development/BuildGuide.md) for Flutter, Git LFS and native dependencies. The interface supports English, German, Arabic and Russian.

[Model setup](docs/development/ModelRecovery.md) · [Contributing](Contributing.md) · [Third-party notices](ThirdPartyNotices.md) · [Brand usage](BrandUsage.md)

© 2026 Ali Ajib · [Contact](mailto:support@qtoapp.de). No source license has been adopted for the original QtO code.
