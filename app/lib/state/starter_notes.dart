import '../models/note.dart';
import 'note_links.dart';
import '../l10n/l10n.dart';

/// Whether the signed-in account existed before this session.
enum AccountOrigin { existing, justCreated }

/// Whether a just-created account gets only the starter notes, or also a
/// workspace filled with examples of every feature.
enum StarterContent { welcome, demo }

// In the app's language when the account is made; they are ordinary notes
// from then on.
String get kStarterWelcomeTitle => L10n.current.starterWelcomeTitle;
String get kStarterChecklistTitle => L10n.current.starterChecklistTitle;
String get kStarterGuideTitle => L10n.current.starterGuideTitle;

/// Links to the other two starter notes, so `[[` is shown working.
String starterWelcomeBody({
  required String checklistId,
  required String guideId,
}) {
  final checklist = noteLinkToken(checklistId, kStarterChecklistTitle);
  final guide = noteLinkToken(guideId, kStarterGuideTitle);

  return L10n.current.starterWelcomeBody(checklist, guide);
}

String get kStarterGuideBody => L10n.current.starterGuideBody;

/// [newId] supplies each row's id.
List<ChecklistItem> starterChecklistItems(String Function() newId) => [
  ChecklistItem(id: newId(), text: L10n.current.starterItemTick),
  ChecklistItem(id: newId(), text: L10n.current.starterItemPlan),
  ChecklistItem(id: newId(), text: L10n.current.starterItemTrain, depth: 1),
  ChecklistItem(id: newId(), text: L10n.current.starterItemStay, depth: 1),
];
