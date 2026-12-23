import 'package:cheflab/core/l10n/l10n_extension.dart';
import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/utils/step_timer_parser.dart';
import 'package:cheflab/features/recipe_detail/cooking_mode_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _timerTestRecipe = Recipe(
  id: 'cook-mode-demo',
  title: 'Sopa Rápida de Tomate',
  description: 'Sopa casera para probar Modo Cocina v1.2.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 5,
  cookTimeMinutes: 15,
  category: 'Almuerzo',
  ingredients: [
    Ingredient(
      name: 'Tomates maduros',
      amount: 4,
      unit: 'unidades',
      metricAmount: 400,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Aceite de oliva',
      amount: 2,
      unit: 'cdas',
      metricAmount: 30,
      metricUnit: 'ml',
    ),
  ],
  instructions: [
    'Sofríe el ajo por 3 segundos en aceite caliente sin quemarlo.',
    'Añade los tomates y cocina a fuego medio durante 15 minutos.',
    'Licúa y deja reposar 5 min antes de servir.',
  ],
  nutrition: NutritionInfo(
    calories: 240,
    proteinG: 6,
    carbsG: 24,
    fatG: 14,
    fiberG: 4,
    sugarG: 8,
    sodiumMg: 310,
  ),
);

void main() {
  group('step_timer_parser', () {
    test('detects Spanish duration units including min, seg, horas, h, ranges, and compounds', () {
      final t1 = detectStepTimers(
        'Hornea a 180 °C durante 25 minutos y deja reposar 5 min.',
      );
      expect(
        t1.map((t) => t.duration).toList(),
        [const Duration(minutes: 25), const Duration(minutes: 5)],
      );

      final t2 = detectStepTimers(
        'Bate 45 segundos o 30 seg a velocidad alta con 2 hojas de laurel.',
      );
      expect(
        t2.map((t) => t.duration).toList(),
        [const Duration(seconds: 45), const Duration(seconds: 30)],
      );

      final t3 = detectStepTimers('Marina el pollo por 2 horas o 1.5 h.');
      expect(
        t3.map((t) => t.duration).toList(),
        [const Duration(hours: 2), const Duration(minutes: 90)],
      );

      final t4 = detectStepTimers('Cocina a fuego lento 1 hora y 30 minutos.');
      expect(t4.map((t) => t.duration).toList(), [
        const Duration(hours: 1, minutes: 30),
      ]);

      final t5 = detectStepTimers('Hierve durante 10 a 15 minutos.');
      expect(t5.map((t) => t.duration).toList(), [const Duration(minutes: 10)]);
    });

    test('detects English duration units including minutes, mins, seconds, secs, hours, hr', () {
      final t1 = detectStepTimers(
        'Simmer for 20 minutes, then broil for 3 mins and sear 30 secs.',
      );
      expect(
        t1.map((t) => t.duration).toList(),
        [
          const Duration(minutes: 20),
          const Duration(minutes: 3),
          const Duration(seconds: 30),
        ],
      );

      final t2 = detectStepTimers(
        'Slow cook for 2 hours or 1 hr 15 minutes (10-12 seconds garnish).',
      );
      expect(
        t2.map((t) => t.duration).toList(),
        [
          const Duration(hours: 2),
          const Duration(hours: 1, minutes: 15),
          const Duration(seconds: 10),
        ],
      );
    });

    test('ignores non-time numbers and formats countdown clock cleanly', () {
      expect(
        detectStepTimers('Agrega 200 g de harina, 2 huevos y 2 hojas de laurel a 180 °C.'),
        isEmpty,
      );
      expect(formatCountdownClock(const Duration(seconds: 45)), '00:45');
      expect(formatCountdownClock(const Duration(minutes: 5, seconds: 7)), '05:07');
      expect(
        formatCountdownClock(const Duration(hours: 1, minutes: 5, seconds: 9)),
        '01:05:09',
      );
    });
  });

  group('CookModeScreen widget', () {
    testWidgets(
      'supports checkable ingredients, 1-tap auto-detected timer countdown, pause/reset, and completion alert',
      (WidgetTester tester) async {
        Set<int> syncedChecked = const {};

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: CookModeScreen(
              recipe: _timerTestRecipe,
              targetServings: 2,
              activeUnit: MeasurementUnit.metric,
              initialCompletedSteps: const {},
              onCheckedIngredientsChanged: (updated) => syncedChecked = updated,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Progress & large step display.
        expect(find.text('Modo Cocina'), findsOneWidget);
        expect(find.text('Paso 1 de 3'), findsOneWidget);
        expect(find.text('Ingredientes (0/2)'), findsOneWidget);

        // 2. Open checkable Ingredients sheet and cross off first ingredient.
        await tester.tap(find.byKey(const Key('cook_mode_ingredients_chip')));
        await tester.pumpAndSettle();
        expect(find.text('0 de 2 listos'), findsOneWidget);

        await tester.tap(find.text('Tomates maduros'));
        await tester.pumpAndSettle();
        expect(syncedChecked, {0});
        expect(find.text('1 de 2 listos'), findsOneWidget);

        // Close sheet and confirm badge updated.
        Navigator.of(tester.element(find.text('Tomates maduros'))).pop();
        await tester.pumpAndSettle();
        expect(find.text('Ingredientes (1/2)'), findsOneWidget);

        // 3. Auto-detected timer button on step 1 ("3 segundos") -> start countdown.
        final startBtn = find.byKey(const Key('cook_mode_timer_btn_0_3'));
        expect(startBtn, findsOneWidget);
        expect(find.text('Iniciar 3 s'), findsOneWidget);

        await tester.tap(startBtn);
        await tester.pump();
        expect(find.byKey(const Key('cook_mode_active_timer_card')), findsOneWidget);
        expect(find.text('00:03'), findsOneWidget);

        // Tick 1 second -> 00:02.
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('00:02'), findsOneWidget);

        // Pause -> clock stops advancing.
        await tester.tap(
          find.byKey(const Key('cook_mode_timer_pause_resume_btn')),
        );
        await tester.pump();
        expect(find.text('En pausa'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('00:02'), findsOneWidget);

        // Reset -> back to 00:03 (paused).
        await tester.tap(find.byKey(const Key('cook_mode_timer_reset_btn')));
        await tester.pump();
        expect(find.text('00:03'), findsOneWidget);

        // Resume and let timer finish -> shows completion alert.
        await tester.tap(
          find.byKey(const Key('cook_mode_timer_pause_resume_btn')),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        expect(find.text('00:00'), findsOneWidget);
        expect(find.text('¡Tiempo terminado!'), findsOneWidget);

        // Dismiss timer cleanly.
        await tester.tap(find.byKey(const Key('cook_mode_timer_dismiss_btn')));
        await tester.pump();
        expect(
          find.byKey(const Key('cook_mode_active_timer_card')),
          findsNothing,
        );
      },
    );

    testWidgets('renders localized English Cook Mode labels and timers', (
      WidgetTester tester,
    ) async {
      const englishRecipe = Recipe(
        id: 'en-pasta',
        title: 'Quick Garlic Pasta',
        description: 'Fast dinner.',
        imageUrl: '',
        sourceUrl: '',
        sourcePlatform: SourcePlatform.manual,
        servings: 2,
        prepTimeMinutes: 5,
        cookTimeMinutes: 10,
        category: 'Dinner',
        ingredients: [
          Ingredient(
            name: 'Spaghetti',
            amount: 2,
            unit: 'cups',
            metricAmount: 200,
            metricUnit: 'g',
          ),
        ],
        instructions: ['Boil pasta for 8 minutes until al dente.'],
        nutrition: NutritionInfo(
          calories: 380,
          proteinG: 12,
          carbsG: 68,
          fatG: 6,
          fiberG: 3,
          sugarG: 2,
          sodiumMg: 210,
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: CookModeScreen(
            recipe: englishRecipe,
            targetServings: 2,
            activeUnit: MeasurementUnit.cups,
            initialCompletedSteps: {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cook Mode'), findsOneWidget);
      expect(find.text('Step 1 of 1'), findsOneWidget);
      expect(find.text('Ingredients (0/1)'), findsOneWidget);
      expect(find.text('Detected timers'), findsOneWidget);
      expect(find.text('Start 8 min'), findsOneWidget);
    });
  });
}
