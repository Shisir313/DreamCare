import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../auth/presentation/providers/auth_provider_simple.dart';

class RegistrationProfileWizardScreen extends ConsumerStatefulWidget {
  const RegistrationProfileWizardScreen({super.key});

  @override
  ConsumerState<RegistrationProfileWizardScreen> createState() =>
      _RegistrationProfileWizardScreenState();
}

class _RegistrationProfileWizardScreenState
    extends ConsumerState<RegistrationProfileWizardScreen> {
  final ImagePicker _picker = ImagePicker();
  final _nameController = TextEditingController();
  final _heightController = TextEditingController(text: '165');
  final _weightController = TextEditingController(text: '60');
  final _ageController = TextEditingController(text: '25');

  int _step = 0; // 0..4 (1 of 5 .. 5 of 5)
  bool _isSaving = false;

  // Step 1: Personal Info
  XFile? _profilePhoto;
  DateTime? _dob;
  String _gender = 'Female';

  // Step 2: Skin Type, Fitzpatrick Tone, Conditions
  String _skinType = 'dry';
  int _fitzpatrickIndex = 2; // 0..5 (Type I .. VI)
  final Set<String> _conditions = {'acne'};

  // Step 3: Concerns, Routine, Daily Habits
  final Set<String> _concerns = {'dark_spots', 'large_pores'};
  String _routineLevel = 'Basic'; // None, Basic, Moderate, Extensive
  int _sunExposureIndex = 1; // 0=Minimal, 1=Moderate (1-2h), 2=High (3h+)
  int _waterIntakeIndex = 2; // 0=Low (<4), 1=Moderate (4-7), 2=Ideal (8+)

  // Step 5: Hydration
  int _dailyGlasses = 8;
  bool _remindersEnabled = true;
  String _reminderSchedule = 'Every 2 hours · 8:00 AM–8:00 PM';

  static const _fitzpatrickColors = <Color>[
    Color(0xFFFDE0D2),
    Color(0xFFF5C49E),
    Color(0xFFDB9B68),
    Color(0xFFBC7B4B),
    Color(0xFF8C522E),
    Color(0xFF4D2B1B),
  ];

  static const _fitzpatrickBackendValues = <String>[
    'fair',
    'fair',
    'medium',
    'olive',
    'olive',
    'deep',
  ];

  static const _fitzpatrickLabels = <String>[
    'Type I Tone',
    'Type II Tone',
    'Type III Tone',
    'Type IV Tone',
    'Type V Tone',
    'Type VI Tone',
  ];

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    if (user != null) {
      if (user.name.isNotEmpty) _nameController.text = user.name;
      if (user.dateOfBirth != null) {
        _dob = user.dateOfBirth;
        _ageController.text = _calculateAge(_dob!).toString();
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  int _calculateAge(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age.clamp(1, 120);
  }

  double get _bmi {
    final h = double.tryParse(_heightController.text.trim()) ?? 0;
    final w = double.tryParse(_weightController.text.trim()) ?? 0;
    if (h <= 0 || w <= 0) return 0;
    final hm = h / 100.0;
    return w / (hm * hm);
  }

  Future<void> _pickPhoto() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (image != null && mounted) {
        setState(() => _profilePhoto = image);
      }
    } catch (_) {}
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 25, 1, 1),
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year - 10, now.month, now.day),
    );
    if (picked != null && mounted) {
      setState(() {
        _dob = picked;
        _ageController.text = _calculateAge(picked).toString();
      });
    }
  }

  Future<void> _openSkinTypeAssessment() async {
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _SkinTypeAssessmentPage(initialSkinType: _skinType),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _skinType = selected);
    }
  }

  Future<void> _completeOnboarding() async {
    setState(() => _isSaving = true);
    try {
      final api = ref.read(apiClientProvider);

      final name = _nameController.text.trim();
      if (name.isNotEmpty || _dob != null) {
        await api.patch(
          '/auth/me/',
          data: {
            if (name.isNotEmpty) 'name': name,
            if (_dob != null)
              'date_of_birth': _dob!.toIso8601String().split('T').first,
          },
        );
      }

      final mappedRoutineLevel = switch (_routineLevel) {
        'None' || 'Basic' => 'beginner',
        'Moderate' => 'intermediate',
        _ => 'advanced',
      };

      final mappedSunExposure = switch (_sunExposureIndex) {
        0 => 'low',
        1 => 'moderate',
        _ => 'high',
      };

      await api.patch(
        '/profile/skin/',
        data: {
          'skin_type': _skinType,
          'skin_tone': _fitzpatrickBackendValues[_fitzpatrickIndex],
          'conditions': _conditions.where((c) => c != 'none').toList(),
          'concerns': _concerns.toList(),
          'routine_level': mappedRoutineLevel,
          'sun_exposure': mappedSunExposure,
          'additional_notes': 'Gender: $_gender',
        },
      );

      final heightCm = double.tryParse(_heightController.text.trim());
      final weightKg = double.tryParse(_weightController.text.trim());
      final age = int.tryParse(_ageController.text.trim());

      await api.patch(
        '/profile/lifestyle/',
        data: {
          if (heightCm != null && heightCm >= 50 && heightCm <= 250)
            'height_cm': heightCm,
          if (weightKg != null && weightKg >= 20 && weightKg <= 300)
            'weight_kg': weightKg,
          if (age != null && age > 0) 'age': age,
        },
      );

      await api.put(
        '/hydration/goal/',
        data: {'daily_goal_glasses': _dailyGlasses},
      );
      await api.put(
        '/routines/reminders/',
        data: {'water_reminders_enabled': _remindersEnabled},
      );

      final localStorage = ref.read(localStorageServiceProvider);
      await localStorage.setOnboardingComplete(true);
      await localStorage.setPrivacyConsent(
        given: true,
        timestamp: DateTime.now(),
      );
      ref.read(authProvider.notifier).markOnboarded();

      if (!mounted) return;
      context.go(RouteNames.home);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save profile: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else if (context.canPop()) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: _step > 0 || context.canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                onPressed: _back,
              )
            : null,
        centerTitle: true,
        title: Text(
          'DREAMCARE',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.primary,
            letterSpacing: 1.2,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Center(
              child: Text(
                '${_step + 1} of 5',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: (_step + 1) / 5,
            minHeight: 4,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: switch (_step) {
            0 => _buildStep1(theme, colorScheme),
            1 => _buildStep2(theme, colorScheme),
            2 => _buildStep3(theme, colorScheme),
            3 => _buildStep4(theme, colorScheme),
            _ => _buildStep5(theme, colorScheme),
          },
        ),
      ),
    );
  }

  Widget _buildStep1(ThemeData theme, ColorScheme colorScheme) {
    final dobText = _dob == null
        ? 'Select date of birth'
        : '${_dob!.month.toString().padLeft(2, '0')}/${_dob!.day.toString().padLeft(2, '0')}/${_dob!.year}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "Let's get to know you",
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Welcome to Dreamcare. Tell us a bit about yourself so we can curate your dermatologist-guided experience.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            InkWell(
              onTap: _pickPhoto,
              borderRadius: BorderRadius.circular(44),
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                  image: _profilePhoto != null
                      ? DecorationImage(
                          image: FileImage(File(_profilePhoto!.path)),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _profilePhoto == null
                    ? Icon(
                        Icons.camera_alt_outlined,
                        color: colorScheme.primary,
                        size: 28,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Upload profile photo',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Helps track your skin journey visual records',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Full Name', style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            hintText: 'Your full name',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Date of Birth', style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: _pickDob,
          child: InputDecorator(
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
            ),
            child: Text(dobText),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Gender Identity', style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['Female', 'Male', 'Non-binary', 'Prefer not to say']
              .map(
                (g) => ChoiceChip(
                  label: Text(g),
                  selected: _gender == g,
                  onSelected: (_) => setState(() => _gender = g),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton.icon(
          onPressed: () => setState(() => _step = 1),
          icon: const Icon(Icons.arrow_forward),
          label: const Text('Continue'),
        ),
      ],
    );
  }

  Widget _buildStep2(ThemeData theme, ColorScheme colorScheme) {
    const skinTypes = [
      (
        id: 'dry',
        title: 'Dry',
        desc: 'Feels tight, flakes, needs rich moisture',
      ),
      (
        id: 'oily',
        title: 'Oily',
        desc: 'Shiny, enlarged pores, acne prone',
      ),
      (
        id: 'combination',
        title: 'Combination',
        desc: 'Oily T-zone, drier cheeks',
      ),
      (
        id: 'normal',
        title: 'Normal',
        desc: 'Balanced hydration and comfortable',
      ),
      (
        id: 'sensitive',
        title: 'Sensitive',
        desc: 'Reacts easily to new products',
      ),
    ];

    const conditions = [
      (id: 'acne', label: 'Acne'),
      (id: 'eczema', label: 'Eczema'),
      (id: 'rosacea', label: 'Rosacea'),
      (id: 'psoriasis', label: 'Psoriasis'),
      (id: 'hyperpigmentation', label: 'Hyperpigmentation'),
      (id: 'none', label: 'None of the above'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Select your skin type',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 118,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: skinTypes.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, i) {
              final item = skinTypes[i];
              final selected = _skinType == item.id;
              return InkWell(
                onTap: () => setState(() => _skinType = item.id),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 145,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: selected
                        ? colorScheme.primaryContainer.withValues(alpha: 0.4)
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? colorScheme.primary
                          : colorScheme.outlineVariant,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: Text(
                          item.desc,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: _openSkinTypeAssessment,
          icon: const Icon(Icons.arrow_forward, size: 18),
          label: const Text('Find out your skin type'),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Your Skin Tone spectrum',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Fitzpatrick Scale',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(_fitzpatrickColors.length, (index) {
            final selected = _fitzpatrickIndex == index;
            return GestureDetector(
              onTap: () => setState(() => _fitzpatrickIndex = index),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _fitzpatrickColors[index],
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? colorScheme.primary : Colors.transparent,
                    width: 3,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, color: Colors.white, size: 20)
                    : null,
              ),
            );
          }),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Known skin conditions',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ...conditions.map((c) {
          final checked = _conditions.contains(c.id);
          return CheckboxListTile(
            value: checked,
            title: Text(c.label),
            contentPadding: EdgeInsets.zero,
            dense: true,
            onChanged: (val) {
              setState(() {
                if (c.id == 'none') {
                  _conditions
                    ..clear()
                    ..add('none');
                } else {
                  _conditions.remove('none');
                  if (val == true) {
                    _conditions.add(c.id);
                  } else {
                    _conditions.remove(c.id);
                  }
                }
              });
            },
          );
        }),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: () => setState(() => _step = 2),
          icon: const Icon(Icons.arrow_forward),
          label: const Text('Analyze Habits'),
        ),
      ],
    );
  }

  Widget _buildStep3(ThemeData theme, ColorScheme colorScheme) {
    const concernOptions = [
      (id: 'anti_aging', label: 'Anti-aging'),
      (id: 'dark_spots', label: 'Dark spots'),
      (id: 'dullness', label: 'Dullness'),
      (id: 'large_pores', label: 'Large pores'),
      (id: 'uneven_texture', label: 'Uneven texture'),
      (id: 'sun_damage', label: 'Sun damage'),
      (id: 'acne', label: 'Acne'),
      (id: 'redness', label: 'Redness'),
    ];

    const sunLabels = ['Minimal (<1h)', 'Moderate (1-2h)', 'High (3h+)'];
    const waterLabels = ['Low (<4 cups)', 'Moderate (4-7 cups)', 'Ideal (8+ cups)'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Primary skin concerns',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: concernOptions.map((item) {
            final selected = _concerns.contains(item.id);
            return FilterChip(
              label: Text(item.label),
              selected: selected,
              onSelected: (val) {
                setState(() {
                  if (val) {
                    _concerns.add(item.id);
                  } else {
                    _concerns.remove(item.id);
                  }
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Current skincare routine',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'None', label: Text('None')),
            ButtonSegment(value: 'Basic', label: Text('Basic')),
            ButtonSegment(value: 'Moderate', label: Text('Moderate')),
            ButtonSegment(value: 'Extensive', label: Text('Extensive')),
          ],
          selected: {_routineLevel},
          onSelectionChanged: (s) => setState(() => _routineLevel = s.first),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Daily Habits',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Sun Exposure'),
            Text(
              sunLabels[_sunExposureIndex],
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: _sunExposureIndex.toDouble(),
          min: 0,
          max: 2,
          divisions: 2,
          onChanged: (v) => setState(() => _sunExposureIndex = v.round()),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Water Intake'),
            Text(
              waterLabels[_waterIntakeIndex],
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: _waterIntakeIndex.toDouble(),
          min: 0,
          max: 2,
          divisions: 2,
          onChanged: (v) {
            setState(() {
              _waterIntakeIndex = v.round();
              _dailyGlasses = switch (_waterIntakeIndex) {
                0 => 5,
                1 => 7,
                _ => 8,
              };
            });
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton.icon(
          onPressed: () => setState(() => _step = 3),
          icon: const Icon(Icons.arrow_forward),
          label: const Text('Generate Summary'),
        ),
      ],
    );
  }

  Widget _buildStep4(ThemeData theme, ColorScheme colorScheme) {
    final displayName = _nameController.text.trim().isEmpty
        ? 'Your Profile'
        : _nameController.text.trim();
    final age = _ageController.text.trim();
    final sunText = ['Minimal sun', 'Moderate sun', 'High sun'][_sunExposureIndex];
    final waterText = ['Low hydration', 'Moderate hydration', 'Ideal hydration'][_waterIntakeIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your custom profile is ready',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Review your dermatologist-grade digital derm profile. Click edit on any card to update.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundImage: _profilePhoto != null
                          ? FileImage(File(_profilePhoto!.path))
                          : null,
                      child: _profilePhoto == null
                          ? const Icon(Icons.person)
                          : null,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '$_gender, $age yrs old',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _step = 0),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
                const Divider(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('SKIN PROFILE', style: theme.textTheme.labelMedium),
                    TextButton(
                      onPressed: () => setState(() => _step = 1),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      label: Text(
                        '${_skinType[0].toUpperCase()}${_skinType.substring(1)} Skin Type',
                      ),
                    ),
                    Chip(label: Text(_fitzpatrickLabels[_fitzpatrickIndex])),
                    if (_conditions.isNotEmpty)
                      Chip(label: Text(_conditions.join(', '))),
                  ],
                ),
                const Divider(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'HABITS & CONCERNS',
                      style: theme.textTheme.labelMedium,
                    ),
                    TextButton(
                      onPressed: () => setState(() => _step = 2),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
                Text(
                  'Primary Concerns: ${_concerns.isEmpty ? "None" : _concerns.join(", ").replaceAll("_", " ")}',
                ),
                Text('Routine: $_routineLevel'),
                Text('Habits: $sunText, $waterText'),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.verified_outlined, color: colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Text(
                  'Your personalized clinical treatment guide will build instantly upon completion.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: () => setState(() => _step = 4),
          child: const Text('Continue to Hydration'),
        ),
      ],
    );
  }

  Widget _buildStep5(ThemeData theme, ColorScheme colorScheme) {
    final liters = (_dailyGlasses * 0.25).toStringAsFixed(1);
    final bmi = _bmi;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "Let's talk hydration",
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Add your measurements, then set a daily water goal that works for you.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _heightController,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Height',
                  suffixText: 'cm',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextField(
                controller: _weightController,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Weight',
                  suffixText: 'kg',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Age',
                  suffixText: 'yrs',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Your BMI', style: theme.textTheme.titleMedium),
                Text(
                  bmi > 0 ? bmi.toStringAsFixed(1) : '--',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.local_drink_outlined, color: colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Daily water goal',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Recommended',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filledTonal(
                    onPressed: _dailyGlasses > 4
                        ? () => setState(() => _dailyGlasses--)
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Column(
                    children: [
                      Text(
                        '$liters L / day',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '$_dailyGlasses glasses of 250 ml',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.md),
                  IconButton.filledTonal(
                    onPressed: _dailyGlasses < 16
                        ? () => setState(() => _dailyGlasses++)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchListTile(
          value: _remindersEnabled,
          title: const Text('Remind me to drink water'),
          subtitle: const Text('Gentle nudges throughout your day'),
          contentPadding: EdgeInsets.zero,
          onChanged: (v) => setState(() => _remindersEnabled = v),
        ),
        if (_remindersEnabled)
          DropdownButtonFormField<String>(
            initialValue: _reminderSchedule,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.access_time),
            ),
            items: const [
              DropdownMenuItem(
                value: 'Every 2 hours · 8:00 AM–8:00 PM',
                child: Text('Every 2 hours · 8:00 AM–8:00 PM'),
              ),
              DropdownMenuItem(
                value: 'Every 3 hours · 9:00 AM–9:00 PM',
                child: Text('Every 3 hours · 9:00 AM–9:00 PM'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _reminderSchedule = v);
            },
          ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: _isSaving ? null : _completeOnboarding,
          child: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Complete Profile'),
        ),
      ],
    );
  }
}

class _SkinTypeAssessmentPage extends StatefulWidget {
  const _SkinTypeAssessmentPage({required this.initialSkinType});

  final String initialSkinType;

  @override
  State<_SkinTypeAssessmentPage> createState() =>
      _SkinTypeAssessmentPageState();
}

class _SkinTypeAssessmentPageState extends State<_SkinTypeAssessmentPage> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSkinType == 'sensitive'
        ? 'dry'
        : widget.initialSkinType;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    const options = [
      (id: 'dry', title: 'Tight or flaky', tag: 'Dry'),
      (id: 'oily', title: 'Shiny all over', tag: 'Oily'),
      (
        id: 'combination',
        title: 'Oily T-zone, drier cheeks',
        tag: 'Combination',
      ),
      (id: 'normal', title: 'Comfortable and balanced', tag: 'Normal'),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Back to Skin profile')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'OPTIONAL • SKIN PROFILE',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Assessment',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Get to know your skin with three simple observations at home.',
              ),
              const SizedBox(height: AppSpacing.md),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('1. Cleanse gently — Use a gentle cleanser, then pat dry.'),
                      SizedBox(height: 8),
                      Text('2. Wait about 30 minutes — Wait without applying products.'),
                      SizedBox(height: 8),
                      Text('3. Notice your skin — Check your T-zone and cheeks.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'What do you notice?',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ...options.map((opt) {
                final selected = _selected == opt.id;
                return Card(
                  color: selected
                      ? colorScheme.primaryContainer.withValues(alpha: 0.4)
                      : null,
                  child: ListTile(
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: colorScheme.primary,
                    ),
                    title: Text(opt.title),
                    trailing: Text(
                      opt.tag,
                      style: TextStyle(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () => setState(() => _selected = opt.id),
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(_selected),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Use this skin type'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
