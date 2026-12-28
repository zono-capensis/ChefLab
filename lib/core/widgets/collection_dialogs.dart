import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_extension.dart';
import '../models/models.dart';
import '../providers/collections_provider.dart';

const List<String> collectionEmojiOptions = [
  '📚',
  '❤️',
  '⚡',
  '🥗',
  '🍲',
  '🍰',
  '🔥',
  '🥑',
];

/// Opens a dialog to create a new local recipe collection (name + emoji icon).
Future<({String name, String emoji})?> showCreateCollectionDialog(
  BuildContext context,
) {
  return showDialog<({String name, String emoji})>(
    context: context,
    builder: (_) => const _CreateCollectionDialog(),
  );
}

class _CreateCollectionDialog extends StatefulWidget {
  const _CreateCollectionDialog();

  @override
  State<_CreateCollectionDialog> createState() =>
      _CreateCollectionDialogState();
}

class _CreateCollectionDialogState extends State<_CreateCollectionDialog> {
  final TextEditingController _controller = TextEditingController();
  String _selectedEmoji = collectionEmojiOptions.first;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    return AlertDialog(
      key: const Key('create_collection_dialog'),
      title: Text(l10n.collectionsCreateTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('create_collection_name_field'),
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.collectionsNameLabel,
                hintText: l10n.collectionsNameHint,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.collectionsEmojiLabel,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final emoji in collectionEmojiOptions)
                  ChoiceChip(
                    label: Text(emoji, style: const TextStyle(fontSize: 18)),
                    selected: _selectedEmoji == emoji,
                    showCheckmark: false,
                    selectedColor: colorScheme.primaryContainer,
                    onSelected: (_) =>
                        setState(() => _selectedEmoji = emoji),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('create_collection_confirm_btn'),
          onPressed: () {
            final name = _controller.text.trim();
            if (name.isEmpty) return;
            Navigator.of(context).pop((name: name, emoji: _selectedEmoji));
          },
          child: Text(l10n.collectionsCreateAction),
        ),
      ],
    );
  }
}

/// Opens a bottom sheet letting the user toggle which custom collections contain [recipe],
/// or create a brand-new collection inline and assign [recipe] to it immediately.
Future<void> showAssignCollectionsSheet(
  BuildContext context,
  WidgetRef ref,
  Recipe recipe,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      return Consumer(
        builder: (context, sheetRef, _) {
          final l10n = context.l10n;
          final theme = Theme.of(context);
          final colorScheme = theme.colorScheme;
          final collections = sheetRef.watch(collectionsProvider);

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(
                key: const Key('assign_collections_sheet'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.collectionsAssignTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('assign_sheet_new_collection_btn'),
                        onPressed: () async {
                          final created = await showCreateCollectionDialog(
                            context,
                          );
                          if (created == null) return;
                          sheetRef
                              .read(collectionsProvider.notifier)
                              .createCollection(
                                name: created.name,
                                emoji: created.emoji,
                                initialRecipeIds: [recipe.id],
                              );
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(l10n.collectionsNewBtn),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (collections.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        l10n.collectionsAssignEmpty,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: collections.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final col = collections[index];
                          final isMember = col.containsRecipe(recipe.id);
                          return CheckboxListTile(
                            key: Key('assign_collection_tile_${col.id}'),
                            value: isMember,
                            controlAffinity: ListTileControlAffinity.leading,
                            secondary: Text(
                              col.emoji,
                              style: const TextStyle(fontSize: 20),
                            ),
                            title: Text(
                              col.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onChanged: (_) {
                              sheetRef
                                  .read(collectionsProvider.notifier)
                                  .toggleRecipeInCollection(
                                    collectionId: col.id,
                                    recipeId: recipe.id,
                                  );
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
