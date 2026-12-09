import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_spacing.dart';

/// Screen for capturing a product photo or entering ingredients to evaluate skin compatibility.
class ProductScannerScreen extends StatefulWidget {
  const ProductScannerScreen({super.key});

  @override
  State<ProductScannerScreen> createState() => _ProductScannerScreenState();
}

class _ProductScannerScreenState extends State<ProductScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _productController = TextEditingController();
  final TextEditingController _ingredientsController = TextEditingController();

  XFile? _selectedImage;
  _ProductAnalysisResult? _analysisResult;
  bool _isAnalyzing = false;

  // Sample product ingredient lists for quick testing without taking a photo.
  static const List<({String name, String ingredients})> _presets = [
    (
      name: 'Cetaphil Gentle Skin Cleanser',
      ingredients:
          'Aqua, Cetyl Alcohol, Propylene Glycol, Sodium Lauryl Sulfate, Stearyl Alcohol, Methylparaben, Propylparaben, Butylparaben',
    ),
    (
      name: 'Niacinamide 10% + Zinc 1% Serum',
      ingredients:
          'Aqua, Niacinamide, Pentylene Glycol, Zinc PCA, Tamarindus Indica Seed Gum, Xanthan Gum, Isoceteth-20, Ethoxydiglycol, Phenoxyethanol',
    ),
    (
      name: 'Adapalene 0.1% Acne Gel',
      ingredients:
          'Adapalene, Carbomer 940, Edetate Disodium, Methylparaben, Poloxamer 182, Propylene Glycol, Purified Water, Sodium Hydroxide',
    ),
    (
      name: 'Fragranced Clarifying Toner',
      ingredients:
          'Aqua, Alcohol Denat, Salicylic Acid, Parfum, Fragrance, Linalool, Limonene, Menthol',
    ),
  ];

  @override
  void dispose() {
    _productController.dispose();
    _ingredientsController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (!mounted || image == null) return;
      setState(() {
        _selectedImage = image;
        _analysisResult = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not access image: $e')),
      );
    }
  }

  void _applyPreset(({String name, String ingredients}) preset) {
    setState(() {
      _productController.text = preset.name;
      _ingredientsController.text = preset.ingredients;
      _analysisResult = null;
    });
  }

  Future<void> _analyzeProduct() async {
    final productName = _productController.text.trim();
    final ingredientsText = _ingredientsController.text.trim();

    if (_selectedImage == null &&
        productName.isEmpty &&
        ingredientsText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Take a photo or enter a product name / ingredients to scan.',
          ),
        ),
      );
      return;
    }

    setState(() => _isAnalyzing = true);
    // Brief delay so the loading indicator is visible before presenting local analysis results.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;

    // Combine product name and ingredient list so keyword matching covers both inputs.
    final combinedInput = [
      if (productName.isNotEmpty) productName,
      if (ingredientsText.isNotEmpty) ingredientsText,
    ].join(', ');

    setState(() {
      _isAnalyzing = false;
      _analysisResult = _IngredientAnalyzer.analyze(
        productName: productName.isEmpty ? 'Scanned Product' : productName,
        rawText: combinedInput,
        hasImage: _selectedImage != null,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Scan Product')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _buildImageCaptureCard(theme, colorScheme),
          const SizedBox(height: AppSpacing.md),
          _buildInputCard(theme, colorScheme),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: _isAnalyzing ? null : _analyzeProduct,
            icon: _isAnalyzing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.qr_code_scanner),
            label: Text(_isAnalyzing ? 'Analyzing...' : 'Analyze Ingredients'),
          ),
          if (_analysisResult != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _buildResultCard(theme, colorScheme, _analysisResult!),
          ],
        ],
      ),
    );
  }

  Widget _buildImageCaptureCard(ThemeData theme, ColorScheme colorScheme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Product Label Photo',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Capture the front or ingredient list of your skincare product.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_selectedImage != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(_selectedImage!.path),
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Camera'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputCard(ThemeData theme, ColorScheme colorScheme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Product & Ingredients',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _productController,
              decoration: const InputDecoration(
                labelText: 'Product Name',
                hintText: 'e.g., Niacinamide 10% Serum',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _ingredientsController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Ingredients (comma-separated)',
                hintText: 'e.g., Aqua, Niacinamide, Hyaluronic Acid, Parfum',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Quick Test Presets',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _presets
                  .map(
                    (preset) => ActionChip(
                      label: Text(preset.name),
                      onPressed: () => _applyPreset(preset),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(
    ThemeData theme,
    ColorScheme colorScheme,
    _ProductAnalysisResult result,
  ) {
    final Color badgeColor = switch (result.verdict) {
      _ScanVerdict.skinFriendly => Colors.green,
      _ScanVerdict.caution => Colors.orange,
      _ScanVerdict.irritant => colorScheme.error,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    result.productName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${result.score}/100 · ${result.verdictLabel}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: badgeColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (result.beneficialActives.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Beneficial Actives',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              ...result.beneficialActives.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: Colors.green,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item)),
                    ],
                  ),
                ),
              ),
            ],
            if (result.cautions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Cautions & Potential Irritants',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              ...result.cautions.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: badgeColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item)),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                result.advice,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ScanVerdict { skinFriendly, caution, irritant }

class _ProductAnalysisResult {
  const _ProductAnalysisResult({
    required this.productName,
    required this.score,
    required this.verdict,
    required this.beneficialActives,
    required this.cautions,
    required this.advice,
  });

  final String productName;
  final int score;
  final _ScanVerdict verdict;
  final List<String> beneficialActives;
  final List<String> cautions;
  final String advice;

  String get verdictLabel => switch (verdict) {
    _ScanVerdict.skinFriendly => 'Skin Friendly',
    _ScanVerdict.caution => 'Use with Caution',
    _ScanVerdict.irritant => 'Potential Irritant',
  };
}

class _IngredientAnalyzer {
  static const Map<String, String> _beneficialMap = {
    'niacinamide': 'Niacinamide — calms inflammation and supports skin barrier',
    'hyaluronic acid': 'Hyaluronic Acid — lightweight hydration',
    'ceramide': 'Ceramides — restores moisture barrier',
    'salicylic acid': 'Salicylic Acid (BHA) — unclogs pores & targets acne',
    'azelaic acid': 'Azelaic Acid — reduces redness and post-acne marks',
    'adapalene': 'Adapalene (Retinoid) — regulates cell turnover for acne',
    'zinc': 'Zinc — helps balance sebum and soothe irritation',
    'panthenol': 'Panthenol (Vitamin B5) — soothes and hydrates',
    'centella': 'Centella Asiatica — calms sensitive skin',
    'glycerin': 'Glycerin — gentle humectant for daily hydration',
    'zinc oxide': 'Zinc Oxide — broad-spectrum mineral UV protection',
  };

  static const Map<String, (String message, int penalty)> _cautionMap = {
    'fragrance': ('Fragrance — common trigger for sensitive skin', 20),
    'parfum': ('Parfum — added fragrance may irritate reactive skin', 20),
    'alcohol denat': ('Alcohol Denat — can strip moisture barrier', 20),
    'sd alcohol': ('SD Alcohol — drying for sensitive or dry skin', 20),
    'sodium lauryl sulfate': (
      'Sodium Lauryl Sulfate (SLS) — harsh surfactant, may dry skin',
      15,
    ),
    'menthol': ('Menthol — cooling agent that can cause stinging', 15),
    'linalool': ('Linalool — fragrance allergen', 10),
    'limonene': ('Limonene — fragrance allergen', 10),
    'coconut oil': ('Coconut Oil — high comedogenic rating for acne-prone skin', 15),
  };

  static _ProductAnalysisResult analyze({
    required String productName,
    required String rawText,
    required bool hasImage,
  }) {
    final normalized = rawText.toLowerCase();
    final beneficial = <String>[];
    final cautions = <String>[];
    // Start from a neutral-positive baseline and adjust based on detected actives/irritants.
    var score = 88;

    for (final entry in _beneficialMap.entries) {
      if (normalized.contains(entry.key)) {
        beneficial.add(entry.value);
        score += 3;
      }
    }

    for (final entry in _cautionMap.entries) {
      if (normalized.contains(entry.key)) {
        cautions.add(entry.value.$1);
        score -= entry.value.$2;
      }
    }

    // Clamp score so extreme ingredient lists never hit 0 or 100.
    score = score.clamp(20, 98);

    // Multiple irritants or a low score classify as potential irritant; any caution lowers to caution.
    final verdict = cautions.length >= 2 || score < 60
        ? _ScanVerdict.irritant
        : cautions.isNotEmpty || score < 78
        ? _ScanVerdict.caution
        : _ScanVerdict.skinFriendly;

    final String advice;
    if (normalized.contains('adapalene') || normalized.contains('retinol')) {
      advice =
          'Apply a pea-sized amount at night on dry skin and always wear SPF 30+ the next morning.';
    } else if (cautions.isNotEmpty) {
      advice =
          'Patch-test on your inner forearm for 24 hours before applying to your face, especially if you have sensitive or acne-prone skin.';
    } else if (beneficial.isEmpty && hasImage) {
      advice =
          'Photo attached! Add the ingredient list text above for a detailed active & irritant breakdown.';
    } else {
      advice =
          'Looks balanced for daily use. Introduce one new product at a time and monitor your skin for 1–2 weeks.';
    }

    return _ProductAnalysisResult(
      productName: productName,
      score: score,
      verdict: verdict,
      beneficialActives: beneficial,
      cautions: cautions,
      advice: advice,
    );
  }
}
