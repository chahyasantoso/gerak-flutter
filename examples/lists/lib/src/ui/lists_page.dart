import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/lists_state.dart';
import '../state/lists_controller.dart';
import 'animated_section.dart';
import 'cover_section.dart';
import 'helix_section.dart';

/// The page: the section's title (with a shuffle button on the animated list), the section, an add
/// button, and a bar to switch sections.
class ListsPage extends StatelessWidget {
  const ListsPage({super.key});

  static const _icons = {
    Section.animated: Icons.view_agenda_outlined,
    Section.coverFlow: Icons.view_carousel_outlined,
    Section.helix: Icons.threesixty,
  };

  @override
  Widget build(BuildContext context) {
    final section = context.select<ListsController, Section>(
      (controller) => controller.section,
    );
    final controller = context.read<ListsController>();
    return Scaffold(
      appBar: AppBar(
        title: Text(section.title),
        actions: [
          if (section == Section.animated)
            IconButton(
              tooltip: 'Shuffle the items',
              onPressed: controller.shuffle,
              icon: const Icon(Icons.shuffle),
            ),
        ],
      ),
      body: switch (section) {
        Section.animated => const AnimatedSection(),
        Section.coverFlow => const CoverSection(),
        Section.helix => const HelixSection(),
      },
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add an item',
        onPressed: controller.add,
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: section.index,
        onDestinationSelected: (index) =>
            controller.show(Section.values[index]),
        destinations: [
          for (final shown in Section.values)
            NavigationDestination(
              icon: Icon(_icons[shown]),
              label: shown.label,
            ),
        ],
      ),
    );
  }
}
