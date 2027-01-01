import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n_extension.dart';
import '../../core/utils/shopping_aisle_classifier.dart';
import '../pantry/pantry_provider.dart';
import 'shopping_list_provider.dart';

class ShoppingListScreen extends ConsumerStatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  ConsumerState<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends ConsumerState<ShoppingListScreen> {
  final TextEditingController _addController = TextEditingController();
  bool _hideItemsInPantry = false;
  bool _groupByAisle = true;

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  void _addManual() {
    final text = _addController.text.trim();
    if (text.isEmpty) return;
    ref.read(shoppingListProvider.notifier).addManualItem(text);
    _addController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final items = ref.watch(shoppingListProvider);
    final pantryItems = ref.watch(pantryProvider);

    bool inPantry(ShoppingListItem item) =>
        isIngredientInPantry(item.name, pantryItems);

    final pendingAll = items.where((item) => !item.checked).toList();
    final pendingInPantryCount = pendingAll.where(inPantry).length;
    final pendingVisible = _hideItemsInPantry
        ? pendingAll.where((item) => !inPantry(item)).toList()
        : pendingAll;
    final completed = items.where((item) => item.checked).toList();
    final aisleGroups = _groupByAisle
        ? groupByShoppingAisle(pendingVisible, (item) => item.name)
        : const <ShoppingAisleGroup<ShoppingListItem>>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shoppingListTitle),
        actions: [
          if (completed.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(shoppingListProvider.notifier).clearChecked();
              },
              child: Text(l10n.shoppingListClearPurchased),
            ),
          if (items.isNotEmpty)
            IconButton(
              tooltip: l10n.shoppingListClearAllTooltip,
              onPressed: () {
                ref.read(shoppingListProvider.notifier).clearAll();
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(l10n.shoppingListClearedSnack),
                    ),
                  );
              },
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _addController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addManual(),
                  decoration: InputDecoration(
                    hintText: l10n.shoppingListAddHint,
                    prefixIcon: const Icon(Icons.add_shopping_cart_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _addManual,
                child: Text(l10n.shoppingListAddBtn),
              ),
            ],
          ),
          if (pendingAll.isNotEmpty) ...[
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              key: const Key('shopping_view_mode_toggle'),
              segments: [
                ButtonSegment<bool>(
                  value: true,
                  icon: const Icon(Icons.storefront_outlined, size: 17),
                  label: Text(
                    l10n.shoppingViewGrouped,
                    key: const Key('shopping_view_grouped_btn'),
                  ),
                ),
                ButtonSegment<bool>(
                  value: false,
                  icon: const Icon(Icons.view_list_rounded, size: 17),
                  label: Text(
                    l10n.shoppingViewSimple,
                    key: const Key('shopping_view_simple_btn'),
                  ),
                ),
              ],
              selected: {_groupByAisle},
              onSelectionChanged: (selected) {
                setState(() => _groupByAisle = selected.first);
              },
            ),
          ],
          if (pendingInPantryCount > 0) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('shopping_pantry_crosscheck_banner'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.kitchen_rounded,
                    size: 18,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.shoppingListInPantryBanner(pendingInPantryCount),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilterChip(
                    key: const Key('shopping_hide_pantry_chip'),
                    label: Text(l10n.shoppingListHideInPantry),
                    selected: _hideItemsInPantry,
                    visualDensity: VisualDensity.compact,
                    onSelected: (selected) {
                      setState(() => _hideItemsInPantry = selected);
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: 0.7,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.shopping_bag_outlined,
                      size: 36,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.shoppingListEmptyTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.shoppingListEmptyBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            if (pendingVisible.isNotEmpty) ...[
              if (_groupByAisle) ...[
                for (final group in aisleGroups) ...[
                  _AisleSectionHeader(
                    key: Key('shopping_aisle_header_${group.aisle.name}'),
                    emoji: group.aisle.emoji,
                    title: group.aisle.localizedLabel(l10n),
                    count: group.items.length,
                  ),
                  const SizedBox(height: 6),
                  Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: group.items.length,
                      separatorBuilder: (context, index) => const Divider(),
                      itemBuilder: (context, index) {
                        final item = group.items[index];
                        return _ShoppingItemRow(
                          item: item,
                          isInPantry: inPantry(item),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ] else ...[
                _ListSectionTitle(
                  title: l10n.shoppingListToBuy,
                  count: pendingVisible.length,
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: pendingVisible.length,
                    separatorBuilder: (context, index) => const Divider(),
                    itemBuilder: (context, index) {
                      final item = pendingVisible[index];
                      return _ShoppingItemRow(
                        item: item,
                        isInPantry: inPantry(item),
                      );
                    },
                  ),
                ),
              ],
            ] else if (pendingAll.isNotEmpty && _hideItemsInPantry) ...[
              Card(
                color: colorScheme.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.shoppingListAllHiddenInPantry,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
            if (completed.isNotEmpty) ...[
              const SizedBox(height: 20),
              _ListSectionTitle(
                title: l10n.shoppingListPurchased,
                count: completed.length,
              ),
              const SizedBox(height: 8),
              Card(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: completed.length,
                  separatorBuilder: (context, index) => const Divider(),
                  itemBuilder: (context, index) {
                    final item = completed[index];
                    return _ShoppingItemRow(
                      item: item,
                      isInPantry: inPantry(item),
                    );
                  },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AisleSectionHeader extends StatelessWidget {
  const _AisleSectionHeader({
    super.key,
    required this.emoji,
    required this.title,
    required this.count,
  });

  final String emoji;
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 17)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _ListSectionTitle extends StatelessWidget {
  const _ListSectionTitle({
    required this.title,
    required this.count,
  });

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _ShoppingItemRow extends ConsumerWidget {
  const _ShoppingItemRow({
    required this.item,
    required this.isInPantry,
  });

  final ShoppingListItem item;
  final bool isInPantry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListTile(
      leading: Checkbox(
        value: item.checked,
        onChanged: (_) {
          ref.read(shoppingListProvider.notifier).toggleChecked(item.id);
        },
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              item.name,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                decoration: item.checked ? TextDecoration.lineThrough : null,
                color: item.checked
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.onSurface,
              ),
            ),
          ),
          if (isInPantry && !item.checked) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                l10n.shoppingListInPantryTag,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: (item.quantity.isNotEmpty || item.recipeTitle.isNotEmpty)
          ? Text(
              [
                if (item.quantity.isNotEmpty) item.quantity,
                if (item.recipeTitle.isNotEmpty) item.recipeTitle,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: IconButton(
        tooltip: l10n.shoppingListRemoveTooltip,
        icon: const Icon(Icons.close_rounded, size: 18),
        onPressed: () {
          ref.read(shoppingListProvider.notifier).removeItem(item.id);
        },
      ),
      onTap: () {
        ref.read(shoppingListProvider.notifier).toggleChecked(item.id);
      },
    );
  }
}
