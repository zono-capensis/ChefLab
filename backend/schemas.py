from __future__ import annotations

from enum import Enum
from typing import Annotated, Literal

from pydantic import AliasChoices, BaseModel, Field, field_validator

# Límites máximos razonables alineados con RecipeValidator de Flutter.
MAX_PREP_MINUTES = 600
MAX_COOK_MINUTES = 1440
MAX_SERVINGS = 24
MAX_INGREDIENT_AMOUNT = 10_000.0
MAX_METRIC_AMOUNT = 100_000.0
MAX_TOTAL_WEIGHT_GRAMS = 100_000.0
MAX_URL_LENGTH = 2048
MAX_TITLE_LENGTH = 160
MAX_DESCRIPTION_LENGTH = 1000
MAX_INGREDIENT_NAME_LENGTH = 150
MAX_UNIT_LENGTH = 50
MAX_INSTRUCTION_LENGTH = 1000
MAX_INGREDIENTS_COUNT = 80
MAX_INSTRUCTIONS_COUNT = 60
MAX_PANTRY_ITEMS = 50
MAX_PANTRY_ITEM_LENGTH = 80

PantryItemStr = Annotated[str, Field(min_length=1, max_length=MAX_PANTRY_ITEM_LENGTH)]
InstructionStr = Annotated[str, Field(min_length=1, max_length=MAX_INSTRUCTION_LENGTH)]
DietTagStr = Annotated[str, Field(min_length=1, max_length=40)]
TitleStr = Annotated[str, Field(min_length=1, max_length=MAX_TITLE_LENGTH)]


class SourcePlatform(str, Enum):
    api = "api"
    youtube = "youtube"
    tiktok = "tiktok"
    instagram = "instagram"
    facebook = "facebook"
    web = "web"
    manual = "manual"


RecipeCategory = Literal[
    "Desayuno",
    "Desayunos",
    "Almuerzo",
    "Almuerzos",
    "Cena",
    "Cenas",
    "Saludable",
    "Postres",
    "Dulce",
]

DietTagLiteral = Literal[
    "keto",
    "sin_azucar",
    "vegetariana",
    "vegana",
    "alta_proteina",
]

SupportedLanguage = Literal["es", "en"]


def _normalize_lang(value: object) -> str:
    if isinstance(value, str) and value.strip().lower().startswith("en"):
        return "en"
    return "es"


def _clean_string_list(
    value: object,
    *,
    max_items: int,
    max_item_length: int,
    keep_last: bool = False,
) -> list[str]:
    if not isinstance(value, list):
        return []
    cleaned = [
        item[:max_item_length]
        for raw in value
        if (item := str(raw).strip())
    ]
    if len(cleaned) > max_items:
        return cleaned[-max_items:] if keep_last else cleaned[:max_items]
    return cleaned


class ExtractRequest(BaseModel):
    url: str = Field(
        ...,
        min_length=8,
        max_length=MAX_URL_LENGTH,
        description="Enlace público de YouTube, Instagram, TikTok, Facebook o cualquier blog/sitio web de recetas.",
    )

    @field_validator("url")
    @classmethod
    def strip_url(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("La URL no puede estar vacía.")
        return cleaned


class GenerateRequest(BaseModel):
    query: str = Field(
        ...,
        min_length=2,
        max_length=120,
        description="Nombre del plato o ingrediente deseado (ej. 'ajiaco', 'salchicha').",
    )
    pantryIngredients: list[PantryItemStr] = Field(
        default_factory=list,
        max_length=MAX_PANTRY_ITEMS,
        description="Ingredientes opcionales que el usuario ya tiene en Mi despensa.",
    )
    lang: SupportedLanguage = Field(
        default="es",
        description="Idioma de respuesta opcional ('es' o 'en'). Por defecto 'es'.",
    )

    @field_validator("lang", mode="before")
    @classmethod
    def normalize_lang_field(cls, value: object) -> str:
        return _normalize_lang(value)

    @field_validator("query")
    @classmethod
    def strip_query(cls, value: str) -> str:
        cleaned = value.strip()
        if len(cleaned) < 2:
            raise ValueError("Escribe al menos 2 caracteres para generar una receta.")
        return cleaned

    @field_validator("pantryIngredients", mode="before")
    @classmethod
    def clean_pantry_ingredients(cls, value: object) -> list[str]:
        return _clean_string_list(
            value,
            max_items=MAX_PANTRY_ITEMS,
            max_item_length=MAX_PANTRY_ITEM_LENGTH,
        )


class SuggestRequest(BaseModel):
    """Request payload for `POST /suggest` returning up to 5 distinct AI recipes in one call."""

    query: str = Field(
        default="",
        max_length=120,
        description="Texto opcional de búsqueda o ingrediente principal.",
    )
    category: str | None = Field(
        default=None,
        max_length=40,
        description="Categoría opcional (Desayuno, Almuerzo, Cena, Dulce).",
    )
    dietTags: list[DietTagStr] = Field(
        default_factory=list,
        max_length=10,
        validation_alias=AliasChoices("dietTags", "diet_tags"),
        description="Filtros de dieta activos (keto, sin_azucar, vegetariana, vegana, alta_proteina).",
    )
    pantryIngredients: list[PantryItemStr] = Field(
        default_factory=list,
        max_length=MAX_PANTRY_ITEMS,
        validation_alias=AliasChoices("pantryIngredients", "pantry_ingredients"),
        description="Ingredientes opcionales de Mi despensa.",
    )
    count: int = Field(
        default=5,
        ge=1,
        le=5,
        description="Cantidad de recetas distintas a sugerir en una sola llamada (por defecto 5).",
    )
    excludeTitles: list[TitleStr] = Field(
        default_factory=list,
        max_length=25,
        validation_alias=AliasChoices("excludeTitles", "exclude_titles"),
        description="Títulos ya sugeridos en la sesión que la IA debe evitar repetir.",
    )
    lang: SupportedLanguage = Field(
        default="es",
        description="Idioma de respuesta ('es' o 'en').",
    )

    @field_validator("lang", mode="before")
    @classmethod
    def normalize_lang_field(cls, value: object) -> str:
        return _normalize_lang(value)

    @field_validator("query", mode="before")
    @classmethod
    def clean_query(cls, value: object) -> str:
        if not isinstance(value, str):
            return ""
        return value.strip()

    @field_validator("pantryIngredients", mode="before")
    @classmethod
    def clean_pantry_ingredients(cls, value: object) -> list[str]:
        return _clean_string_list(
            value,
            max_items=MAX_PANTRY_ITEMS,
            max_item_length=MAX_PANTRY_ITEM_LENGTH,
        )

    @field_validator("dietTags", mode="before")
    @classmethod
    def clean_diet_tags(cls, value: object) -> list[str]:
        return _clean_string_list(
            value,
            max_items=10,
            max_item_length=40,
        )

    @field_validator("excludeTitles", mode="before")
    @classmethod
    def clean_exclude_titles(cls, value: object) -> list[str]:
        return _clean_string_list(
            value,
            max_items=25,
            max_item_length=MAX_TITLE_LENGTH,
            keep_last=True,
        )


class IngredientSchema(BaseModel):
    name: str = Field(
        ...,
        min_length=1,
        max_length=MAX_INGREDIENT_NAME_LENGTH,
        description="Nombre del ingrediente en español.",
    )
    amount: float = Field(
        ...,
        ge=0,
        le=MAX_INGREDIENT_AMOUNT,
        description="Cantidad en unidad casera (tazas, cdas, unidades).",
    )
    unit: str = Field(
        ...,
        min_length=1,
        max_length=MAX_UNIT_LENGTH,
        description="Unidad casera en español (taza, tazas, cda, cdas, cdta, unidad, pizca).",
    )
    metricAmount: float = Field(
        ...,
        ge=0,
        le=MAX_METRIC_AMOUNT,
        description="Cantidad equivalente en gramos o mililitros.",
    )
    metricUnit: Literal["g", "ml"] = Field(
        ...,
        description="Unidad métrica: estrictamente 'g' o 'ml'.",
    )
    optional: bool = Field(
        default=False,
        description="Indica si el ingrediente es opcional.",
    )


class NutritionInfoSchema(BaseModel):
    calories: int = Field(
        ...,
        ge=0,
        le=10_000,
        description="Calorías estimadas por porción (kcal).",
    )
    proteinG: float = Field(
        ...,
        ge=0,
        le=500.0,
        description="Proteína en gramos por porción.",
    )
    carbsG: float = Field(
        ...,
        ge=0,
        le=1000.0,
        description="Carbohidratos en gramos por porción.",
    )
    fatG: float = Field(
        ...,
        ge=0,
        le=500.0,
        description="Grasas totales en gramos por porción.",
    )
    fiberG: float = Field(
        ...,
        ge=0,
        le=250.0,
        description="Fibra dietética en gramos por porción.",
    )
    sugarG: float = Field(
        ...,
        ge=0,
        le=500.0,
        description="Azúcares en gramos por porción.",
    )
    sodiumMg: int = Field(
        ...,
        ge=0,
        le=25_000,
        description="Sodio en miligramos por porción.",
    )


class GeminiSuggestedRecipeItem(BaseModel):
    title: str = Field(..., min_length=2, max_length=MAX_TITLE_LENGTH)
    description: str = Field(..., min_length=6, max_length=MAX_DESCRIPTION_LENGTH)
    imageQuery: str | None = Field(default=None, max_length=160)
    servings: int = Field(default=2, ge=1, le=MAX_SERVINGS)
    prepTimeMinutes: int = Field(default=10, ge=0, le=MAX_PREP_MINUTES)
    cookTimeMinutes: int = Field(default=15, ge=0, le=MAX_COOK_MINUTES)
    category: RecipeCategory = Field(default="Almuerzo")
    region: str | None = Field(default=None, max_length=80)
    dietTags: list[DietTagLiteral] = Field(default_factory=list, max_length=10)
    ingredients: list[IngredientSchema] = Field(
        ...,
        min_length=1,
        max_length=MAX_INGREDIENTS_COUNT,
    )
    instructions: list[InstructionStr] = Field(
        ...,
        min_length=1,
        max_length=MAX_INSTRUCTIONS_COUNT,
    )
    nutrition: NutritionInfoSchema
    nutritionEstimatedByAi: bool = Field(
        default=False,
        description="True cuando los valores nutricionales fueron estimados por IA.",
    )


class GeminiRecipeSuggestionsBatch(BaseModel):
    recipes: list[GeminiSuggestedRecipeItem] = Field(default_factory=list, max_length=5)


class RecipeSchema(BaseModel):
    """Unified recipe schema matching Flutter's `Recipe.fromJson` field-for-field."""

    id: str = Field(..., min_length=1, max_length=120)
    title: str = Field(..., min_length=1, max_length=MAX_TITLE_LENGTH)
    description: str = Field(..., min_length=1, max_length=MAX_DESCRIPTION_LENGTH)
    imageUrl: str = Field(default="", max_length=MAX_URL_LENGTH)
    imageAuthor: str | None = Field(
        default=None,
        max_length=120,
        description="Nombre del fotógrafo de Unsplash para atribución obligatoria.",
    )
    imageAuthorUrl: str | None = Field(
        default=None,
        max_length=MAX_URL_LENGTH,
        description="Enlace al perfil del fotógrafo en Unsplash con UTM de ChefLab.",
    )
    sourceUrl: str = Field(default="", max_length=MAX_URL_LENGTH)
    sourcePlatform: SourcePlatform
    servings: int = Field(..., ge=1, le=MAX_SERVINGS)
    prepTimeMinutes: int = Field(..., ge=0, le=MAX_PREP_MINUTES)
    cookTimeMinutes: int = Field(..., ge=0, le=MAX_COOK_MINUTES)
    category: RecipeCategory
    region: str | None = Field(
        default=None,
        max_length=80,
        description="País o región culinaria (ej. 'Colombia', 'Perú', 'México').",
    )
    totalWeightGrams: float | None = Field(
        default=None,
        ge=0,
        le=MAX_TOTAL_WEIGHT_GRAMS,
        description="Peso total estimado de la receta completa en gramos.",
    )
    dietTags: list[DietTagStr] = Field(
        default_factory=list,
        max_length=10,
        description="Etiquetas de dieta: keto, sin_azucar, vegetariana, vegana, alta_proteina.",
    )
    ingredients: list[IngredientSchema] = Field(
        ...,
        min_length=1,
        max_length=MAX_INGREDIENTS_COUNT,
    )
    instructions: list[InstructionStr] = Field(
        ...,
        min_length=1,
        max_length=MAX_INSTRUCTIONS_COUNT,
    )
    nutrition: NutritionInfoSchema
    nutritionEstimatedByAi: bool = Field(
        default=False,
        description="True cuando los valores nutricionales fueron estimados por IA.",
    )


class SuggestResponse(BaseModel):
    recipes: list[RecipeSchema] = Field(default_factory=list, max_length=5)


class GeminiRecipeExtraction(BaseModel):
    """Structured JSON schema requested from Gemini API."""

    isRecipe: bool = Field(
        ...,
        description="True solo si el contenido describe una receta de cocina real con ingredientes o preparación.",
    )
    reason: str | None = Field(
        default=None,
        max_length=500,
        description="Explicación breve en español si isRecipe es False.",
    )
    title: str = Field(
        default="",
        max_length=MAX_TITLE_LENGTH,
        description="Título atractivo de la receta en español.",
    )
    description: str = Field(
        default="",
        max_length=MAX_DESCRIPTION_LENGTH,
        description="Descripción breve y apetitosa de la receta en español (1-2 frases).",
    )
    imageQuery: str | None = Field(
        default=None,
        max_length=160,
        description="Consulta breve en inglés para buscar una foto real del plato en Unsplash (ej. 'colombian chicken potato soup food').",
    )
    servings: int = Field(default=2, ge=1, le=MAX_SERVINGS)
    prepTimeMinutes: int = Field(default=10, ge=0, le=MAX_PREP_MINUTES)
    cookTimeMinutes: int = Field(default=15, ge=0, le=MAX_COOK_MINUTES)
    category: RecipeCategory = Field(default="Almuerzos")
    ingredients: list[IngredientSchema] = Field(
        default_factory=list,
        max_length=MAX_INGREDIENTS_COUNT,
    )
    instructions: list[InstructionStr] = Field(
        default_factory=list,
        max_length=MAX_INSTRUCTIONS_COUNT,
    )
    nutrition: NutritionInfoSchema = Field(
        default_factory=lambda: NutritionInfoSchema(
            calories=0,
            proteinG=0.0,
            carbsG=0.0,
            fatG=0.0,
            fiberG=0.0,
            sugarG=0.0,
            sodiumMg=0,
        )
    )


class GeminiRecipeTranslation(BaseModel):
    """Structured output schema for translating a Recipe naturally into Spanish
    while preserving all numeric values, units, and nutrition macros intact."""

    title: str = Field(
        ...,
        min_length=1,
        max_length=MAX_TITLE_LENGTH,
        description="Título traducido naturalmente al español.",
    )
    description: str = Field(
        ...,
        min_length=1,
        max_length=MAX_DESCRIPTION_LENGTH,
        description="Descripción traducida al español.",
    )
    category: RecipeCategory = Field(
        ...,
        description="Categoría en español: Desayunos, Almuerzos, Cenas, Saludable o Postres.",
    )
    ingredientNames: list[Annotated[str, Field(min_length=1, max_length=MAX_INGREDIENT_NAME_LENGTH)]] = Field(
        ...,
        min_length=1,
        max_length=MAX_INGREDIENTS_COUNT,
        description="Lista de nombres de ingredientes traducidos al español en el mismo orden exacto.",
    )
    instructions: list[InstructionStr] = Field(
        ...,
        min_length=1,
        max_length=MAX_INSTRUCTIONS_COUNT,
        description="Lista de pasos de preparación traducidos al español en el mismo orden exacto.",
    )


class AdaptRequest(BaseModel):
    recipe: RecipeSchema
    targetDiet: DietTagLiteral = Field(
        ...,
        description="Dieta objetivo: keto, sin_azucar, vegetariana, vegana o alta_proteina.",
    )
    lang: SupportedLanguage = Field(
        default="es",
        description="Idioma de respuesta opcional ('es' o 'en'). Por defecto 'es'.",
    )

    @field_validator("lang", mode="before")
    @classmethod
    def normalize_lang_field(cls, value: object) -> str:
        return _normalize_lang(value)


class GeminiAdaptedRecipeBody(BaseModel):
    title: str = Field(..., min_length=2, max_length=MAX_TITLE_LENGTH)
    description: str = Field(..., min_length=10, max_length=MAX_DESCRIPTION_LENGTH)
    servings: int = Field(..., ge=1, le=MAX_SERVINGS)
    prepTimeMinutes: int = Field(..., ge=0, le=MAX_PREP_MINUTES)
    cookTimeMinutes: int = Field(..., ge=0, le=MAX_COOK_MINUTES)
    category: RecipeCategory
    totalWeightGrams: float | None = Field(
        default=None,
        ge=0,
        le=MAX_TOTAL_WEIGHT_GRAMS,
    )
    dietTags: list[DietTagLiteral] = Field(default_factory=list, max_length=10)
    ingredients: list[IngredientSchema] = Field(
        ...,
        min_length=1,
        max_length=MAX_INGREDIENTS_COUNT,
    )
    instructions: list[InstructionStr] = Field(
        ...,
        min_length=1,
        max_length=MAX_INSTRUCTIONS_COUNT,
    )
    nutrition: NutritionInfoSchema
    nutritionEstimatedByAi: bool = Field(
        default=False,
        description="True cuando los valores nutricionales fueron estimados por IA.",
    )


class GeminiRecipeAdaptation(BaseModel):
    feasible: bool = Field(
        ...,
        description="True solo si la adaptación culinaria tiene sentido real y queda deliciosa.",
    )
    message: str = Field(
        ...,
        min_length=5,
        max_length=1000,
        description="Mensaje claro en español explicando el resultado o por qué no conviene adaptarla.",
    )
    adaptationNote: str | None = Field(
        default=None,
        max_length=500,
        description="Nota corta en español resumiendo qué ingredientes o pasos se ajustaron.",
    )
    adaptedRecipe: GeminiAdaptedRecipeBody | None = Field(
        default=None,
        description="Receta adaptada completa en español cuando feasible es True.",
    )


class AdaptResponse(BaseModel):
    feasible: bool
    message: str = Field(..., max_length=1000)
    adaptationNote: str | None = Field(default=None, max_length=500)
    adaptedRecipe: RecipeSchema | None = None


class HealthResponse(BaseModel):
    status: Literal["ok"] = "ok"
