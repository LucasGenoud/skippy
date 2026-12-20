import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/workspace.dart';
import 'package:skippy/state/chat_reach.dart';

void main() {
  const recipes = NoteCollection(
    id: 'c1',
    workspaceId: 'work',
    name: 'Recipes',
  );
  const plans = NoteCollection(id: 'c2', workspaceId: 'work', name: 'Plans');
  const home = Workspace(id: 'home', name: 'Home', isDefault: true);
  const work = Workspace(
    id: 'work',
    name: 'Work',
    collections: [recipes, plans],
    ai: WorkspaceAi(switches: AiSwitches(chat: false)),
  );
  const places = ChatPlaces(
    workspaces: [home, work],
    workspace: work,
    collection: recipes,
  );

  test('offers only choices that differ', () {
    expect(places.reaches, ChatReach.values);
    const alone = ChatPlaces(
      workspaces: [work],
      workspace: work,
      collection: null,
    );
    expect(alone.reaches, [ChatReach.workspace]);
    expect(alone.effective(ChatReach.collection), ChatReach.workspace);
    expect(alone.effective(ChatReach.all), ChatReach.workspace);
  });

  test('names the place, where new notes go, and what is left out', () {
    expect(places.nameOf(ChatReach.collection), 'Work › Recipes');
    expect(places.nameOf(ChatReach.workspace), 'Work');
    expect(places.nameOf(ChatReach.all), 'All workspaces');
    expect(places.newNotesIn(ChatReach.workspace), 'Work › Recipes');
    expect(places.newNotesIn(ChatReach.all), 'Home');
    expect(places.closedToChat, ['Work']);
  });
}
