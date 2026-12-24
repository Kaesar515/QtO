# QtO · Quick Thought Organizer

QtO is an Android notes app that can suggest tasks, events and routines from what you write.

[Google Play](https://play.google.com/store/apps/details?id=de.qtoapp.qto) · [Architecture](docs/development/Architecture.md) · [Build for Android](docs/development/BuildGuide.md) · [Test results](docs/development/Verification.md)

I started QtO with two goals in mind. I wanted to learn Flutter and understand how to deploy a large language model (LLM) on a phone. That meant choosing a model that fits in memory, running it locally and turning its responses into tasks and events the app can display and edit. I was especially interested in how to keep the app responsive on less powerful devices and what to do when the phone gets hot.

I think much of the AI we use in the future will run quietly inside familiar apps, on devices small enough to carry every day. What interests me is how much an app can understand from what we're already doing. If I jot down a meeting on my way out the door, why should I have to ask an assistant to turn it into a calendar event?

QtO is my way of trying that idea. With local AI enabled, I save a note and get on with my day. The model processes it in the background, and I can review the suggestions later. My note stays on the phone during inference, and I don't need an AI subscription.

## One note, four suggestions

I wrote down a Friday meeting with John, a presentation to prepare and a habit I wanted to start. I left the title blank and made a couple of typos.

| 1 · Capture | 2 · Refined note | 3 · Review |
| :---: | :---: | :---: |
| [![Untitled note about a meeting, a presentation and drinking water](docs/screenshots/capture.jpg)](docs/screenshots/capture.jpg) | [![QtO adds a title, separates the three thoughts and flags four suggestions](docs/screenshots/refined.jpg)](docs/screenshots/refined.jpg) | [![Editable event, task, routine and work label before confirmation](docs/screenshots/review.jpg)](docs/screenshots/review.jpg) |

QtO suggested a **meeting**, a **preparation task**, a **daily routine** and a **work label**. I wrote 9 AM, but I never said when the meeting would end. QtO suggested 10 AM. That's why I kept the original note available and made the proposed times editable.

## Review later or ask directly

The AI Inbox collects suggestions across notes. Once I accept the preparation task, I can open it in Tasks and see the note that gave it context. I can also chat with the model directly. Here I asked what it could do in English, then asked it to answer again in German.

| AI Inbox | Task and source note | On-device chat |
| :---: | :---: | :---: |
| [![Four pending suggestions with individual confirmation buttons](docs/screenshots/inbox.jpg)](docs/screenshots/inbox.jpg) | [![Prepare presentation expanded to show the meeting note](docs/screenshots/task.jpg)](docs/screenshots/task.jpg) | [![The model answers in English and switches to German on request](docs/screenshots/chat.jpg)](docs/screenshots/chat.jpg) |

<details>
<summary>More screenshots · Calendar, tasks, routines and progress</summary>

After confirmation, I can choose a calendar app for the meeting, find the presentation in Tasks and check off the morning routine.

| Calendar handoff | Today’s tasks | Daily routine |
| :---: | :---: | :---: |
| [![Android asks which calendar app to use](docs/screenshots/calendar.jpg)](docs/screenshots/calendar.jpg) | [![Prepare presentation in the Today list](docs/screenshots/tasks.jpg)](docs/screenshots/tasks.jpg) | [![Drink water checked off for today](docs/screenshots/routine.jpg)](docs/screenshots/routine.jpg) |

These screens show the navigation menu, a separate note being processed in the background and the routine statistics.

| Navigation | Background processing | Statistics |
| :---: | :---: | :---: |
| [![Light theme with labels, archive, export and settings](docs/screenshots/menu.jpg)](docs/screenshots/menu.jpg) | [![A different note marked Refining while the notes list is available](docs/screenshots/refining.jpg)](docs/screenshots/refining.jpg) | [![Routine progress, heatmap and streaks](docs/screenshots/statistics.jpg)](docs/screenshots/statistics.jpg) |

</details>

## How I built it

QtO saves the original note before it asks the model to do anything. That means I can keep writing while the phone works through the queue, or use the organizer without installing a model.

The diagram shows the Android path with local AI enabled. Notes and chat share one runtime. The dotted lines show what controls when inference can run.

```mermaid
flowchart TB
    subgraph ui["Flutter · Riverpod"]
        notes["Notes and AI Inbox"]
        chat["Chat"]
    end
    subgraph app["Application services · Dart"]
        processor["Note processor<br/>Queue and validate"]
        runtime["AI runtime manager"]
        scheduler["Work scheduler"]
        heat["Thermal guard"]
    end
    bridge["Dart FFI ↔ C++ bridge"]
    model["On-device inference<br/>LiteRT-LM · Gemma"]
    db[("Drift · SQLite")]
    notes <-->|Save and review| db
    notes -->|Queue note| processor
    processor <-->|Revision and results| db
    processor <-->|Note and suggestions| runtime
    chat <-->|Message and reply| runtime
    scheduler -.->|Work permit| runtime
    heat -.->|Device limits| runtime
    runtime <--> bridge
    bridge <--> model
    classDef local fill:#163b40,color:#ffffff,stroke:#478c87
    class bridge,model local
```

The model can propose a meeting time. Only the user can approve it. If the note changes during inference, QtO checks the revision before saving the result. [Follow a note through the system](docs/development/Architecture.md#one-note-from-capture-to-review) to see where those checks happen.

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

## License

The [PolyForm Noncommercial License 1.0.0](LICENSE) covers original QtO source code, tests and documentation. Commercial reuse outside that license requires a separate written agreement with Ali Ajib. [Third-party licenses](ThirdPartyNotices.md) and [brand rules](BrandUsage.md) apply separately.

**Additional permission for the official app.** Ali Ajib grants you permission to install and run official QtO builds free of charge for ordinary personal and workplace use. This additional permission does not grant rights to sell or commercially redistribute QtO, integrate it into another product or offer it as a hosted service.

Required Notice: Copyright © 2026 Ali Ajib

[Contact](mailto:support@qtoapp.de)
