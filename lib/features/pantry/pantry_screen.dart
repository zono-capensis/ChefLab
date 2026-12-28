import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n_extension.dart';
import '../../core/utils/text_normalizer.dart';
import 'pantry_catalog.dart';
import 'pantry_provider.dart';
import 'pantry_rescue_sheet.dart';

class PantryScreen extends ConsumerStatefulWidget {
  const PantryScreen({super.key});

  @override
  ConsumerState<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends ConsumerState<PantryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _addCustomFromQuery() {
    final raw = _searchController.text.trim();
    if (raw.isEmpty) return;

    final added = ref.read(pantryProvider.notifier).addItem(raw);
    _searchController.clear();
    setState(() => _query = '');

    if (!mounted) return;
    final l10n = context.l10n;
    final label = formatPantryItemLabel(TextNormalizer.normalize(raw));
    final emoji = pantryEmojiFor(TextNormalizer.normalize(raw));

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added
                ? l10n.pantryAddedSnack(emoji, label)
                : l10n.pantryAlreadyAddedSnack(emoji, label),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final pantryItems = ref.watch(pantryProvider);
    final pantrySet = pantryItems.toSet();
    final normalizedQuery = TextNormalizer.normalize(_query);

    final filteredSelectedItems = normalizedQuery.isEmpty
        ? pantryItems
        : pantryItems
              .where(
                (key) =>
                    key.contains(normalizedQuery) ||
                    TextNormalizer.normalize(
                      pantryLabelFor(key),
                    ).contains(normalizedQuery),
              )
              .toList();

    final filteredCategories = <({PantryCategory category, List<PantryCatalogItem> items})>[];
    for (final category in pantryCategories) {
      final matchesCategoryTitle =
          normalizedQuery.isNotEmpty &&
          (TextNormalizer.normalize(category.title).contains(normalizedQuery) ||
              TextNormalizer.normalize(
                category.localizedTitle(l10n),
              ).contains(normalizedQuery));
      final items = normalizedQuery.isEmpty || matchesCategoryTitle
          ? category.items
          : category.items
                .where(
                  (item) => item.normalizedKey.contains(normalizedQuery),
                )
                .toList();
      if (items.isNotEmpty) {
        filteredCategories.add((category: category, items: items));
      }
    }

    final canQuickAddCustom =
        normalizedQuery.isNotEmpty && !pantrySet.contains(normalizedQuery);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.pantryTitle),
        actions: [
          if (pantryItems.isNotEmpty) ...[
            TextButton.icon(
              onPressed: () => context.go('/explore'),
              icon: const Icon(Icons.restaurant_menu_rounded, size: 18),
              label: Text(l10n.pantryViewRecipes),
            ),
            IconButton(
              tooltip: l10n.pantryClearTooltip,
              onPressed: () {
                ref.read(pantryProvider.notifier).clearAll();
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(l10n.pantryClearedSnack),
                    ),
                  );
              },
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          ],
        ],
      ),
      floatingActionButton: pantryItems.isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('pantry_cook_with_this_btn'),
              onPressed: () => showPantryRescueSheet(context, ref),
              icon: const Icon(Icons.auto_awesome_rounded),
              label: Text(l10n.pantryRescueBtn),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.kitchen_rounded,
                  color: colorScheme.onSecondaryContainer,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    pantryItems.isEmpty
                        ? l10n.pantryBannerEmpty
                        : pantryItems.length == 1
                        ? l10n.pantryBannerCountOne
                        : l10n.pantryBannerCountMany(pantryItems.length),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.done,
                  onChanged: (value) => setState(() => _query = value),
                  onSubmitted: (_) => _addCustomFromQuery(),
                  decoration: InputDecoration(
                    hintText: l10n.pantrySearchHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            tooltip: l10n.exploreClearSearchTooltip,
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _query.trim().isEmpty ? null : _addCustomFromQuery,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.pantryAddButton),
              ),
            ],
          ),
          if (canQuickAddCustom) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: Text(
                  pantryEmojiFor(normalizedQuery),
                  style: const TextStyle(fontSize: 16),
                ),
                label: Text(
                  l10n.pantryQuickAdd(
                    TextNormalizer.formatDisplayLabel(_query),
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onPressed: _addCustomFromQuery,
              ),
            ),
          ],
          if (pantryItems.isNotEmpty) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                Text(
                  l10n.pantryInYourPantry,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${pantryItems.length}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (filteredSelectedItems.isEmpty)
              Text(
                l10n.pantryNoSelectedMatch(_query),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: filteredSelectedItems.map((normalizedKey) {
                  final emoji = pantryEmojiFor(normalizedKey);
                  final label = pantryLabelFor(normalizedKey);
                  return InputChip(
                    label: Text('$emoji $label'),
                    selected: true,
                    showCheckmark: false,
                    deleteIcon: const Icon(Icons.close_rounded, size: 16),
                    deleteButtonTooltipMessage: l10n.pantryRemoveChipTooltip,
                    onPressed: () {
                      ref.read(pantryProvider.notifier).removeItem(normalizedKey);
                    },
                    onDeleted: () {
                      ref.read(pantryProvider.notifier).removeItem(normalizedKey);
                    },
                  );
                }).toList(),
              ),
          ],
          const SizedBox(height: 20),
          if (filteredCategories.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      defaultCustomPantryEmoji,
                      style: TextStyle(fontSize: 36),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.pantryNotFoundTitle(_query),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.pantryNotFoundBody,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final entry in filteredCategories) ...[
              _PantryCategoryCard(
                category: entry.category,
                visibleItems: entry.items,
                selectedSet: pantrySet,
                onToggleItem: (item) {
                  ref.read(pantryProvider.notifier).toggleItem(item.name);
                },
                onToggleCategoryAll: (selectAll) {
                  final keys = entry.category.items.map((e) => e.name);
                  if (selectAll) {
                    ref.read(pantryProvider.notifier).addAll(keys);
                  } else {
                    ref.read(pantryProvider.notifier).removeAll(keys);
                  }
                },
              ),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}

class _PantryCategoryCard extends StatelessWidget {
  const _PantryCategoryCard({
    required this.category,
    required this.visibleItems,
    required this.selectedSet,
    required this.onToggleItem,
    required this.onToggleCategoryAll,
  });

  final PantryCategory category;
  final List<PantryCatalogItem> visibleItems;
  final Set<String> selectedSet;
  final ValueChanged<PantryCatalogItem> onToggleItem;
  final ValueChanged<bool> onToggleCategoryAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final totalCount = category.items.length;
    final selectedCount = category.items
        .where((item) => selectedSet.contains(item.normalizedKey))
        .length;
    final allSelected = selectedCount == totalCount && totalCount > 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  category.emoji,
                  style: const TextStyle(fontSize: 20),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          category.localizedTitle(l10n),
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: selectedCount > 0
                              ? colorScheme.secondaryContainer
                              : colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$selectedCount/$totalCount',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: selectedCount > 0
                                ? colorScheme.onSecondaryContainer
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => onToggleCategoryAll(!allSelected),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Text(
                    allSelected ? l10n.pantryDeselectAll : l10n.pantrySelectAll,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: visibleItems.map((item) {
                final isSelected = selectedSet.contains(item.normalizedKey);
                return FilterChip(
                  label: Text('${item.emoji} ${item.name}'),
                  selected: isSelected,
                  showCheckmark: true,
                  onSelected: (_) => onToggleItem(item),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
