import 'package:iron_coach/core/metric_limits.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/numeric_input.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../core/widgets/iron_text_field.dart';
import '../../../data/models/active_workout_session.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/training_plan.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/exercise_repository.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../../data/repositories/workout_repository.dart';
import '../../home/application/home_dashboard_provider.dart';
import '../../home/application/home_plan_provider.dart';
import '../../progress/application/progress_providers.dart';
import '../../settings/application/settings_provider.dart';
import '../application/active_workout_provider.dart';
import '../application/exercise_favorites_provider.dart';
import '../application/workouts_providers.dart';
import 'rest_timer_card.dart';
import 'ates_set_feedback_dialog.dart';
import 'workout_summary_screen.dart';
import 'workout_widgets.dart';

class _SetRowDraft {
  _SetRowDraft({
    required this.setId,
    String weight = '',
    String reps = '',
    this.plannedWeightKg,
    this.plannedReps,
    this.isCompleted = false,
    this.completedAtUtc,
    this.rir,
    this.setType,
    this.techniqueOk,
    this.painReported,
  }) : weightController = TextEditingController(text: weight),
       repsController = TextEditingController(text: reps);

  final String setId;
  final TextEditingController weightController;
  final TextEditingController repsController;
  double? plannedWeightKg;
  int? plannedReps;
  bool isCompleted;
  DateTime? completedAtUtc;
  String? validationError;
  int? rir;
  String? setType;
  bool? techniqueOk;
  bool? painReported;

  bool get hasRecordedData =>
      weightController.text.trim().isNotEmpty ||
      repsController.text.trim().isNotEmpty;

  ActiveSetEntry toModel() {
    final w = double.tryParse(weightController.text.trim());
    final r = int.tryParse(repsController.text.trim());
    return ActiveSetEntry(
      id: setId,
      plannedWeightKg: plannedWeightKg,
      plannedReps: plannedReps,
      recordedWeightKg: w,
      recordedReps: r,
      isCompleted: isCompleted,
      completedAtUtc: completedAtUtc,
      rir: rir,
      setType: setType,
      techniqueOk: techniqueOk,
      painReported: painReported,
    );
  }

  void dispose() {
    weightController.dispose();
    repsController.dispose();
  }
}

class _ExerciseBlockDraft {
  _ExerciseBlockDraft({
    required this.blockId,
    required this.exercise,
    required this.sets,
    this.isLoadingLastSession = true,
  });

  final String blockId;
  Exercise exercise;
  final List<_SetRowDraft> sets;
  bool isLoadingLastSession;
  LastSession? lastSession;

  bool get hasCompletedSets => sets.any((s) => s.isCompleted);

  bool get hasRecordedOrCompletedData =>
      sets.any((s) => s.isCompleted || s.hasRecordedData);

  ActiveExerciseBlock toModel() {
    return ActiveExerciseBlock(
      blockId: blockId,
      exercise: exercise,
      sets: sets.map((s) => s.toModel()).toList(growable: false),
    );
  }

  void dispose() {
    for (final set in sets) {
      set.dispose();
    }
  }
}

enum _ReplaceChoice { cancel, keepProgress, resetSets }

enum _ConflictChoice { resumeCurrent, addToCurrent, startFresh }

/// Workout Logger screen (`/workouts/log`) supporting persistent active sessions,
/// pause/resume elapsed time tracking, planned vs completed sets, in-session
/// exercise/set editing, last-session pre-fill, and PR celebration.
class LogWorkoutScreen extends ConsumerStatefulWidget {
  const LogWorkoutScreen({
    super.key,
    this.initialExercise,
    this.initialExerciseDetail,
    this.initialExerciseId,
    this.initialTemplate,
  });

  final Exercise? initialExercise;
  final ExerciseDetail? initialExerciseDetail;
  final int? initialExerciseId;
  final WorkoutTemplate? initialTemplate;

  @override
  ConsumerState<LogWorkoutScreen> createState() => _LogWorkoutScreenState();
}

class _LogWorkoutScreenState extends ConsumerState<LogWorkoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  final List<_ExerciseBlockDraft> _exercises = <_ExerciseBlockDraft>[];

  late DateTime _selectedDate;
  DateTime _nowUtc = DateTime.now().toUtc();
  Timer? _sessionTickTimer;
  int _idSeed = 0;
  bool _isSubmitting = false;
  bool _isResolvingInitial = false;
  String? _errorMessage;
  bool _templateLoadFailed = false;
  List<TemplateExerciseSpec> _missingTemplateExercises = const [];

  bool get _hasIncomingTarget =>
      widget.initialExercise != null ||
      widget.initialExerciseDetail != null ||
      (widget.initialExerciseId != null && widget.initialExerciseId! > 0) ||
      widget.initialTemplate != null;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _startSessionTicker();
    _isResolvingInitial = widget.initialTemplate != null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initializeSession();
    });
  }

  @override
  void dispose() {
    _sessionTickTimer?.cancel();
    _notesController.dispose();
    for (final block in _exercises) {
      block.dispose();
    }
    super.dispose();
  }

  String _nextId(String prefix) {
    _idSeed++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idSeed';
  }

  void _startSessionTicker() {
    _sessionTickTimer?.cancel();
    _sessionTickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final session = ref.read(activeWorkoutSessionProvider);
      if (session != null && session.isRunning) {
        setState(() => _nowUtc = DateTime.now().toUtc());
      }
    });
  }

  Exercise? _syncInitialExercise() {
    if (widget.initialExercise != null) {
      return widget.initialExercise;
    }
    if (widget.initialExerciseDetail != null) {
      final d = widget.initialExerciseDetail!;
      return Exercise(
        id: d.id,
        name: d.name,
        nameAr: d.nameAr,
        muscleGroup: d.muscleGroup,
        equipment: d.equipment,
        level: d.level,
        category: d.category,
        thumbnailUrl: d.thumbnailUrl,
      );
    }
    return null;
  }

  Future<void> _initializeSession() async {
    final existing = ref.read(activeWorkoutSessionProvider);
    final hasMeaningfulExisting =
        existing != null &&
        (existing.exercises.isNotEmpty || existing.hasRecordedProgress);

    if (hasMeaningfulExisting) {
      _isResolvingInitial = false;
      setState(() => _hydrateFromSession(existing));
      if (_hasIncomingTarget) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _handleIncomingConflict();
          }
        });
      }
      return;
    }

    final template = widget.initialTemplate;
    if (template != null) {
      await _initFromTemplate(template);
      return;
    }

    final immediateExercise = _syncInitialExercise();
    if (immediateExercise != null) {
      ref.read(exerciseNameCacheProvider.notifier).seedExercises([
        immediateExercise,
      ]);
      final block = _ExerciseBlockDraft(
        blockId: _nextId('blk'),
        exercise: immediateExercise,
        sets: <_SetRowDraft>[_SetRowDraft(setId: _nextId('set'))],
        isLoadingLastSession: true,
      );
      setState(() {
        _exercises.add(block);
        _errorMessage = null;
      });
      await ref
          .read(activeWorkoutSessionProvider.notifier)
          .startNewSession(
            dateIso: _formatDateIso(_selectedDate),
            exercises: <ActiveExerciseBlock>[block.toModel()],
          );
      _fetchLastSessionForBlock(block);
      return;
    }

    await ref
        .read(activeWorkoutSessionProvider.notifier)
        .startNewSession(dateIso: _formatDateIso(_selectedDate));
    await _initStartingExercise();
  }

  void _hydrateFromSession(ActiveWorkoutSession session) {
    final settings = ref.read(settingsProvider);
    final parsedDate = _parseIsoDate(session.dateIso);
    if (parsedDate != null) {
      _selectedDate = parsedDate;
    }
    _notesController.text = session.notes;

    for (final b in _exercises) {
      b.dispose();
    }
    _exercises.clear();

    for (final block in session.exercises) {
      ref.read(exerciseNameCacheProvider.notifier).seedExercises([
        block.exercise,
      ]);
      final draft = _ExerciseBlockDraft(
        blockId: block.blockId.isEmpty ? _nextId('blk') : block.blockId,
        exercise: block.exercise,
        sets: block.sets.isEmpty
            ? <_SetRowDraft>[_SetRowDraft(setId: _nextId('set'))]
            : block.sets
                  .map(
                    (s) => _SetRowDraft(
                      setId: s.id.isEmpty ? _nextId('set') : s.id,
                      weight: s.recordedWeightKg != null
                          ? settings.formatWeight(s.recordedWeightKg!)
                          : '',
                      reps: s.recordedReps != null
                          ? s.recordedReps.toString()
                          : '',
                      plannedWeightKg: s.plannedWeightKg,
                      plannedReps: s.plannedReps,
                      isCompleted: s.isCompleted,
                      completedAtUtc: s.completedAtUtc,
                      rir: s.rir,
                      setType: s.setType,
                      techniqueOk: s.techniqueOk,
                      painReported: s.painReported,
                    ),
                  )
                  .toList(),
        isLoadingLastSession: true,
      );
      _exercises.add(draft);
      _fetchLastSessionForBlock(draft, allowAutoPrefill: false);
    }
  }

  Future<void> _handleIncomingConflict() async {
    final strings = AppStrings.forLocale(ref.read(localeProvider));
    final isSingleExercise =
        widget.initialExercise != null ||
        widget.initialExerciseDetail != null ||
        (widget.initialExerciseId != null && widget.initialExerciseId! > 0);

    final choice = await showDialog<_ConflictChoice>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.charcoal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.subtleBorder),
          ),
          title: Text(
            strings.activeSessionConflictTitle,
            style: Theme.of(
              dialogContext,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          content: Text(
            strings.activeSessionConflictBody,
            style: Theme.of(
              dialogContext,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(
                dialogContext,
              ).pop(_ConflictChoice.resumeCurrent),
              child: Text(
                strings.resumeActiveSessionCta,
                style: const TextStyle(color: AppColors.offWhite),
              ),
            ),
            if (isSingleExercise)
              TextButton(
                onPressed: () => Navigator.of(
                  dialogContext,
                ).pop(_ConflictChoice.addToCurrent),
                child: Text(
                  strings.addToCurrentSession,
                  style: const TextStyle(
                    color: AppColors.kiwiLime,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(_ConflictChoice.startFresh),
              child: Text(
                strings.startFreshSession,
                style: const TextStyle(
                  color: AppColors.electricBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted || choice == null || choice == _ConflictChoice.resumeCurrent) {
      return;
    }

    if (choice == _ConflictChoice.addToCurrent) {
      await _initStartingExercise();
      return;
    }

    final template = widget.initialTemplate;
    if (template != null) {
      await _initFromTemplate(template);
      return;
    }

    // Start fresh session replacing existing progress.
    for (final b in _exercises) {
      b.dispose();
    }
    setState(() {
      _exercises.clear();
      _notesController.clear();
      _selectedDate = DateTime.now();
      _errorMessage = null;
    });
    await ref
        .read(activeWorkoutSessionProvider.notifier)
        .startNewSession(dateIso: _formatDateIso(_selectedDate));
    await _initStartingExercise();
  }

  Future<void> _syncSessionExercises() async {
    await ref
        .read(activeWorkoutSessionProvider.notifier)
        .replaceSessionExercises(
          _exercises.map((b) => b.toModel()).toList(growable: false),
        );
  }

  Future<void> _initStartingExercise() async {
    if (widget.initialExercise != null) {
      _addExerciseBlock(widget.initialExercise!);
      return;
    }
    if (widget.initialExerciseDetail != null) {
      final d = widget.initialExerciseDetail!;
      _addExerciseBlock(
        Exercise(
          id: d.id,
          name: d.name,
          nameAr: d.nameAr,
          muscleGroup: d.muscleGroup,
          equipment: d.equipment,
          level: d.level,
          category: d.category,
          thumbnailUrl: d.thumbnailUrl,
        ),
      );
      return;
    }
    if (widget.initialExerciseId != null && widget.initialExerciseId! > 0) {
      setState(() => _isResolvingInitial = true);
      try {
        final detail = await ref
            .read(exerciseRepositoryProvider)
            .getExercise(widget.initialExerciseId!);
        if (!mounted) return;
        ref.read(exerciseNameCacheProvider.notifier).seedDetail(detail);
        _addExerciseBlock(
          Exercise(
            id: detail.id,
            name: detail.name,
            nameAr: detail.nameAr,
            muscleGroup: detail.muscleGroup,
            equipment: detail.equipment,
            level: detail.level,
            category: detail.category,
            thumbnailUrl: detail.thumbnailUrl,
          ),
        );
      } catch (_) {
        // User can still add exercises manually if lookup fails.
      } finally {
        if (mounted) {
          setState(() => _isResolvingInitial = false);
        }
      }
    }
  }

  Future<void> _initFromTemplate(WorkoutTemplate template) async {
    setState(() {
      _isResolvingInitial = true;
      _templateLoadFailed = false;
      _missingTemplateExercises = const [];
    });
    try {
      final repo = ref.read(exerciseRepositoryProvider);
      final matches = await Future.wait(
        template.exercises.map((spec) => _resolveTemplateSpec(repo, spec)),
      );
      if (!mounted) return;

      final missing = [
        for (final (index, exercise) in matches.indexed)
          if (exercise == null) template.exercises[index],
      ];
      if (missing.isNotEmpty || matches.isEmpty) {
        setState(() {
          _missingTemplateExercises = missing;
          _templateLoadFailed = matches.isEmpty;
        });
        return;
      }

      final blocks = [
        for (final (index, exercise) in matches.indexed)
          _ExerciseBlockDraft(
            blockId: _nextId('blk'),
            exercise: exercise!,
            sets: List.generate(template.exercises[index].defaultSets, (_) {
              final reps = template.exercises[index].defaultReps;
              return _SetRowDraft(
                setId: _nextId('set'),
                reps: '$reps',
                plannedReps: reps,
              );
            }),
            isLoadingLastSession: true,
          ),
      ];
      final isArabic = ref.read(localeProvider).languageCode == 'ar';
      final notes = template.title(isArabic: isArabic);
      final date = DateTime.now();
      final save = ref
          .read(activeWorkoutSessionProvider.notifier)
          .startNewSession(
            dateIso: _formatDateIso(date),
            notes: notes,
            exercises: blocks.map((block) => block.toModel()).toList(),
          );
      setState(() {
        for (final block in _exercises) {
          block.dispose();
        }
        _exercises
          ..clear()
          ..addAll(blocks);
        _notesController.text = notes;
        _selectedDate = date;
        _errorMessage = null;
      });
      ref
          .read(exerciseNameCacheProvider.notifier)
          .seedExercises(blocks.map((block) => block.exercise));
      for (final block in blocks) {
        _fetchLastSessionForBlock(block, allowAutoPrefill: false);
      }
      await save;
    } catch (_) {
      if (mounted) setState(() => _templateLoadFailed = true);
    } finally {
      if (mounted) setState(() => _isResolvingInitial = false);
    }
  }

  Future<Exercise?> _resolveTemplateSpec(
    ExerciseRepository repo,
    TemplateExerciseSpec spec,
  ) async {
    final id = spec.exerciseId;
    if (id != null && id > 0) {
      try {
        final detail = await repo.getExercise(id);
        return Exercise(
          id: detail.id,
          name: detail.name,
          nameAr: detail.nameAr,
          muscleGroup: detail.muscleGroup,
          equipment: detail.equipment,
          level: detail.level,
          category: detail.category,
          thumbnailUrl: detail.thumbnailUrl,
        );
      } on ApiException catch (error) {
        if (!error.isNotFound) rethrow;
      }
    }

    final name = spec.fallbackName.trim().toLowerCase();
    final candidates = await repo.listExercises(q: spec.fallbackName);
    for (final exercise in candidates) {
      if (exercise.name.toLowerCase() == name) return exercise;
    }
    return null;
  }

  static String _formatDateIso(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? _parseIsoDate(String raw) {
    final parts = raw.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  static String _formatElapsed(Duration duration) {
    final total = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final seconds = total % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.kiwiLime,
              onPrimary: AppColors.nearBlack,
              surface: AppColors.charcoal,
              onSurface: AppColors.offWhite,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
      await ref
          .read(activeWorkoutSessionProvider.notifier)
          .setDate(_formatDateIso(picked));
    }
  }

  void _addExerciseBlock(Exercise exercise) {
    ref.read(exerciseNameCacheProvider.notifier).seedExercises([exercise]);
    final block = _ExerciseBlockDraft(
      blockId: _nextId('blk'),
      exercise: exercise,
      sets: <_SetRowDraft>[_SetRowDraft(setId: _nextId('set'))],
      isLoadingLastSession: true,
    );
    setState(() {
      _exercises.add(block);
      _errorMessage = null;
    });
    _syncSessionExercises();
    _fetchLastSessionForBlock(block);
  }

  Future<void> _fetchLastSessionForBlock(
    _ExerciseBlockDraft block, {
    bool allowAutoPrefill = true,
  }) async {
    try {
      final last = await ref
          .read(exerciseRepositoryProvider)
          .getLastSession(block.exercise.id);
      if (!mounted || !_exercises.contains(block)) return;

      setState(() {
        block.isLoadingLastSession = false;
        block.lastSession = last;
        if (allowAutoPrefill &&
            last.hasHistory &&
            _hasOnlyBlankInitialRow(block)) {
          _applyLastSessionToBlock(block, last, preserveCompleted: true);
        }
      });
      if (allowAutoPrefill && last.hasHistory) {
        await _syncSessionExercises();
      }
    } catch (_) {
      if (!mounted || !_exercises.contains(block)) return;
      setState(() {
        block.isLoadingLastSession = false;
      });
    }
  }

  bool _hasOnlyBlankInitialRow(_ExerciseBlockDraft block) {
    return block.sets.length == 1 &&
        !block.sets.first.isCompleted &&
        block.sets.first.weightController.text.trim().isEmpty &&
        block.sets.first.repsController.text.trim().isEmpty;
  }

  void _applyLastSessionToBlock(
    _ExerciseBlockDraft block,
    LastSession lastSession, {
    required bool preserveCompleted,
  }) {
    final settings = ref.read(settingsProvider);
    final completed = preserveCompleted
        ? block.sets.where((s) => s.isCompleted).toList(growable: false)
        : const <_SetRowDraft>[];

    for (final existing in block.sets) {
      if (!completed.contains(existing)) {
        existing.dispose();
      }
    }

    final rebuilt = <_SetRowDraft>[...completed];
    final startIdx = completed.length;
    for (var i = startIdx; i < lastSession.sets.length; i++) {
      final s = lastSession.sets[i];
      rebuilt.add(
        _SetRowDraft(
          setId: _nextId('set'),
          weight: settings.formatWeight(s.weightKg),
          reps: s.reps.toString(),
          plannedWeightKg: s.weightKg,
          plannedReps: s.reps,
        ),
      );
    }

    if (rebuilt.isEmpty) {
      for (final s in lastSession.sets) {
        rebuilt.add(
          _SetRowDraft(
            setId: _nextId('set'),
            weight: settings.formatWeight(s.weightKg),
            reps: s.reps.toString(),
            plannedWeightKg: s.weightKg,
            plannedReps: s.reps,
          ),
        );
      }
    }

    block.sets
      ..clear()
      ..addAll(rebuilt);
  }

  Future<void> _handlePrefillLastSession(
    _ExerciseBlockDraft block,
    AppStrings strings,
  ) async {
    final last = block.lastSession;
    if (last == null || !last.hasHistory) return;

    if (block.hasCompletedSets) {
      final confirmed = await _showConfirmDialog(
        title: strings.prefillOverwriteConfirmTitle,
        body: strings.prefillOverwriteConfirmBody,
        confirmLabel: strings.confirmAction,
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() {
      _applyLastSessionToBlock(block, last, preserveCompleted: true);
    });
    await _syncSessionExercises();
  }

  Future<void> _toggleFavorite(Exercise exercise, AppStrings strings) async {
    final wasFavorite = ref
        .read(favoriteExerciseIdsProvider)
        .contains(exercise.id);
    await ref.read(exerciseFavoritesProvider.notifier).toggleFavorite(exercise);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            wasFavorite
                ? strings.removedFromFavoritesMessage
                : strings.addedToFavoritesMessage,
          ),
        ),
      );
  }

  Future<void> _removeExerciseBlock(int index, AppStrings strings) async {
    final block = _exercises[index];
    if (block.hasRecordedOrCompletedData) {
      final confirmed = await _showConfirmDialog(
        title: strings.removeExerciseConfirmTitle,
        body: strings.removeExerciseConfirmBody(
          block.exercise.localizedName(strings.isArabic),
        ),
        confirmLabel: strings.delete,
        isDanger: true,
      );
      if (confirmed != true || !mounted) return;
    }
    final removed = _exercises.removeAt(index);
    removed.dispose();
    setState(() {});
    await _syncSessionExercises();
  }

  Future<void> _replaceExerciseBlock(
    _ExerciseBlockDraft block,
    AppStrings strings,
  ) async {
    final selected = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => _ExercisePickerSheet(strings: strings),
    );
    if (selected == null || !mounted || selected.id == block.exercise.id) {
      return;
    }

    var keepProgress = true;
    if (block.hasRecordedOrCompletedData) {
      final choice = await showDialog<_ReplaceChoice>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: AppColors.charcoal,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: const BorderSide(color: AppColors.subtleBorder),
            ),
            title: Text(
              strings.replaceExerciseConfirmTitle,
              style: Theme.of(
                dialogContext,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            content: Text(
              strings.replaceExerciseConfirmBody(
                block.exercise.localizedName(strings.isArabic),
                selected.localizedName(strings.isArabic),
              ),
              style: Theme.of(
                dialogContext,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_ReplaceChoice.cancel),
                child: Text(
                  strings.cancel,
                  style: const TextStyle(color: AppColors.offWhite),
                ),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_ReplaceChoice.resetSets),
                child: Text(
                  strings.replaceResetSetsAction,
                  style: const TextStyle(
                    color: AppColors.errorRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(
                  dialogContext,
                ).pop(_ReplaceChoice.keepProgress),
                child: Text(
                  strings.replaceKeepProgressAction,
                  style: const TextStyle(
                    color: AppColors.kiwiLime,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          );
        },
      );

      if (choice == null || choice == _ReplaceChoice.cancel || !mounted) {
        return;
      }
      keepProgress = choice == _ReplaceChoice.keepProgress;
    }

    ref.read(exerciseNameCacheProvider.notifier).seedExercises([selected]);
    setState(() {
      block.exercise = selected;
      block.isLoadingLastSession = true;
      block.lastSession = null;
      if (!keepProgress) {
        for (final s in block.sets) {
          s.dispose();
        }
        block.sets
          ..clear()
          ..add(_SetRowDraft(setId: _nextId('set')));
      }
    });
    await _syncSessionExercises();
    _fetchLastSessionForBlock(block, allowAutoPrefill: !keepProgress);
  }

  void _addSetRow(_ExerciseBlockDraft block) {
    final prev = block.sets.isNotEmpty ? block.sets.last : null;
    setState(() {
      block.sets.add(
        _SetRowDraft(
          setId: _nextId('set'),
          weight: prev?.weightController.text.trim() ?? '',
          reps: prev?.repsController.text.trim() ?? '',
          plannedWeightKg: prev?.plannedWeightKg,
          plannedReps: prev?.plannedReps,
        ),
      );
    });
    _syncSessionExercises();
  }

  Future<void> _removeSetRow(
    _ExerciseBlockDraft block,
    int setIndex,
    AppStrings strings,
  ) async {
    if (block.sets.length <= 1) return;
    final target = block.sets[setIndex];
    if (target.isCompleted || target.hasRecordedData) {
      final confirmed = await _showConfirmDialog(
        title: strings.removeSetConfirmTitle,
        body: strings.removeSetConfirmBody,
        confirmLabel: strings.delete,
        isDanger: true,
      );
      if (confirmed != true || !mounted) return;
    }
    final removed = block.sets.removeAt(setIndex);
    removed.dispose();
    setState(() {});
    await _syncSessionExercises();
  }

  Future<void> _toggleSetCompleted(
    _ExerciseBlockDraft block,
    int setIndex,
    AppStrings strings,
  ) async {
    final set = block.sets[setIndex];
    if (set.isCompleted) {
      setState(() {
        set.isCompleted = false;
        set.completedAtUtc = null;
      });
      await _syncSessionExercises();
      return;
    }

    // If recorded reps was omitted while a planned target exists, adopt planned reps.
    if (set.repsController.text.trim().isEmpty && set.plannedReps != null) {
      set.repsController.text = set.plannedReps.toString();
    }
    if (set.weightController.text.trim().isEmpty &&
        set.plannedWeightKg != null) {
      set.weightController.text = ref
          .read(settingsProvider)
          .formatWeight(set.plannedWeightKg!);
    }

    final weight = double.tryParse(set.weightController.text.trim());
    final reps = int.tryParse(set.repsController.text.trim());
    final rowError = _setRowValidationError(weight, reps, strings);
    if (rowError != null) {
      _formKey.currentState?.validate();
      setState(() {
        set.validationError = rowError;
        _errorMessage = strings.fixSetValidationErrors;
      });
      _showValidationSnackBar(rowError);
      return;
    }

    HapticFeedback.mediumImpact();
    SoundService.instance.play(IronSound.setDone);
    setState(() {
      set.isCompleted = true;
      set.completedAtUtc = DateTime.now().toUtc();
      set.validationError = null;
      _errorMessage = null;
    });
    await ref.read(activeWorkoutSessionProvider.notifier).startIfIdle();
    if (mounted) {
      setState(() => _nowUtc = DateTime.now().toUtc());
    }
    await _syncSessionExercises();
  }

  String? _setRowValidationError(
    double? weight,
    int? reps,
    AppStrings strings,
  ) {
    if (weight == null || !MetricLimits.load(weight)) {
      return strings.weightRangeError;
    }
    if (reps == null || reps < 1 || reps > 30) {
      return strings.repsRangeError;
    }
    return null;
  }

  void _showValidationSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
      );
  }

  void _validateRowOnBlur(_SetRowDraft set, AppStrings strings) {
    final weightRaw = set.weightController.text.trim();
    final repsRaw = set.repsController.text.trim();
    String? error;
    if (weightRaw.isNotEmpty) {
      final w = double.tryParse(weightRaw);
      if (w == null || !MetricLimits.load(w)) {
        error = strings.weightRangeError;
      }
    }
    if (error == null && repsRaw.isNotEmpty) {
      final r = int.tryParse(repsRaw);
      if (r == null || r < 1 || r > 30) {
        error = strings.repsRangeError;
      }
    }
    if (set.validationError != error) {
      setState(() => set.validationError = error);
    }
  }

  Future<void> _editSetTarget(
    _ExerciseBlockDraft block,
    int setIndex,
    AppStrings strings,
  ) async {
    final set = block.sets[setIndex];
    final settings = ref.read(settingsProvider);
    final initialWeightText = set.plannedWeightKg != null
        ? settings.formatWeight(set.plannedWeightKg!)
        : '';
    final initialRepsText = set.plannedReps?.toString() ?? '';

    final result = await showDialog<({double? weightKg, int? reps})>(
      context: context,
      builder: (_) => _EditSetTargetDialog(
        initialWeightText: initialWeightText,
        initialRepsText: initialRepsText,
        strings: strings,
      ),
    );

    if (result != null && mounted) {
      setState(() {
        set.plannedWeightKg = result.weightKg;
        set.plannedReps = result.reps;
      });
      await _syncSessionExercises();
    }
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String body,
    required String confirmLabel,
    bool isDanger = false,
  }) {
    final strings = AppStrings.forLocale(ref.read(localeProvider));
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.charcoal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.subtleBorder),
          ),
          title: Text(
            title,
            style: Theme.of(
              dialogContext,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          content: Text(
            body,
            style: Theme.of(
              dialogContext,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                strings.cancel,
                style: const TextStyle(color: AppColors.offWhite),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                confirmLabel,
                style: TextStyle(
                  color: isDanger ? AppColors.errorRed : AppColors.kiwiLime,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _discardSession(AppStrings strings) async {
    final session = ref.read(activeWorkoutSessionProvider);
    final shouldConfirm =
        (session?.hasRecordedProgress ?? false) ||
        (session?.activeElapsedAt(_nowUtc).inSeconds ?? 0) > 5;
    if (shouldConfirm) {
      final confirmed = await _showConfirmDialog(
        title: strings.discardSessionTitle,
        body: strings.discardSessionConfirmBody,
        confirmLabel: strings.discardSessionButton,
        isDanger: true,
      );
      if (confirmed != true || !mounted) return;
    }
    await ref.read(activeWorkoutSessionProvider.notifier).clearSession();
    if (mounted) {
      context.pop();
    }
  }

  Future<void> _openExercisePicker(AppStrings strings) async {
    final selected = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => _ExercisePickerSheet(strings: strings),
    );
    if (selected != null && mounted) {
      _addExerciseBlock(selected);
    }
  }

  Future<void> _submitWorkout(AppStrings strings) async {
    if (_isSubmitting) return;

    final totalSetRows = _exercises.fold<int>(
      0,
      (sum, ex) => sum + ex.sets.length,
    );
    if (_exercises.isEmpty || totalSetRows == 0) {
      setState(() => _errorMessage = strings.workoutNeedsAtLeastOneSetError);
      return;
    }

    final completedCount = _exercises.fold<int>(
      0,
      (sum, ex) => sum + ex.sets.where((s) => s.isCompleted).length,
    );
    final hasAnyCompleted = completedCount > 0;
    final hasUncompletedBlank = _exercises.any(
      (ex) => ex.sets.any((s) => !s.isCompleted && !s.hasRecordedData),
    );

    List<_SetRowDraft> setsToSubmit(_ExerciseBlockDraft block) {
      if (hasAnyCompleted && hasUncompletedBlank) {
        return block.sets.where((s) => s.isCompleted).toList(growable: false);
      }
      return block.sets;
    }

    if (hasAnyCompleted && hasUncompletedBlank) {
      final confirmed = await _showConfirmDialog(
        title: strings.incompleteSetsConfirmTitle,
        body: strings.incompleteSetsConfirmBody(completedCount, totalSetRows),
        confirmLabel: strings.saveWorkoutButton,
      );
      if (confirmed != true || !mounted) return;
    } else {
      if (!(_formKey.currentState?.validate() ?? false)) {
        String? firstError;
        for (final block in _exercises) {
          for (final row in setsToSubmit(block)) {
            final w = double.tryParse(row.weightController.text.trim());
            final r = int.tryParse(row.repsController.text.trim());
            final err = _setRowValidationError(w, r, strings);
            row.validationError = err;
            firstError ??= err;
          }
        }
        setState(() => _errorMessage = strings.fixSetValidationErrors);
        _showValidationSnackBar(firstError ?? strings.fixSetValidationErrors);
        return;
      }
    }

    final setsPayload = <WorkoutSetCreate>[];
    for (final block in _exercises) {
      for (final row in setsToSubmit(block)) {
        final weight = double.tryParse(row.weightController.text.trim());
        final reps = int.tryParse(row.repsController.text.trim());
        final err = _setRowValidationError(weight, reps, strings);
        if (err != null) {
          setState(() {
            row.validationError = err;
            _errorMessage = strings.fixSetValidationErrors;
          });
          _showValidationSnackBar(err);
          return;
        }
        row.validationError = null;
        setsPayload.add(
          WorkoutSetCreate(
            exerciseId: block.exercise.id,
            weightKg: weight!,
            reps: reps!,
            rir: row.rir,
            setType: row.setType,
            techniqueOk: row.techniqueOk,
            painReported: row.painReported,
          ),
        );
      }
    }

    if (setsPayload.isEmpty) {
      setState(() => _errorMessage = strings.workoutNeedsAtLeastOneSetError);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final trimmedNotes = _notesController.text.trim();
    final payload = WorkoutCreate(
      date: _formatDateIso(_selectedDate),
      notes: trimmedNotes.isEmpty ? null : trimmedNotes,
      sets: setsPayload,
    );

    try {
      final previousWorkouts =
          ref.read(workoutHistoryProvider).valueOrNull ?? const <Workout>[];
      final activeSession = ref.read(activeWorkoutSessionProvider);
      final elapsedDuration =
          activeSession?.activeElapsedAt(DateTime.now().toUtc()) ??
          Duration.zero;
      final summaryExercises = _exercises
          .map(
            (b) => WorkoutSummaryExerciseInput(
              exercise: b.exercise,
              lastSession: b.lastSession,
              detail:
                  widget.initialExerciseDetail != null &&
                      widget.initialExerciseDetail!.id == b.exercise.id
                  ? widget.initialExerciseDetail
                  : null,
            ),
          )
          .toList(growable: false);

      final created = await ref
          .read(workoutRepositoryProvider)
          .createWorkout(payload);

      await ref.read(activeWorkoutSessionProvider.notifier).clearSession();
      ref.invalidate(workoutHistoryProvider);
      ref.invalidate(homeDashboardProvider);
      ref.invalidate(yearlyActivityProvider);
      ref.invalidate(activityStatsProvider);
      ref.invalidate(muscleVolumeStatsProvider);
      for (final block in _exercises) {
        ref.invalidate(exerciseProgressProvider(block.exercise.id));
      }

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => WorkoutSummaryScreen(
            input: WorkoutSummaryInput(
              workout: created,
              elapsedDuration: elapsedDuration,
              exercises: summaryExercises,
              previousWorkouts: previousWorkouts,
            ),
          ),
        ),
      );

      if (mounted) {
        context.pop(created);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.localizedMessage(strings));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = strings.errorForStatus(null));
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final settings = ref.watch(settingsProvider);
    final session = ref.watch(activeWorkoutSessionProvider);
    final favoriteIds = ref.watch(favoriteExerciseIdsProvider);
    final textTheme = Theme.of(context).textTheme;

    final hasTemplateError =
        _templateLoadFailed || _missingTemplateExercises.isNotEmpty;
    final canEdit = !_isResolvingInitial && !_isSubmitting;
    final totalSets = _exercises.fold<int>(0, (s, b) => s + b.sets.length);
    final completedSets = _exercises.fold<int>(
      0,
      (s, b) => s + b.sets.where((row) => row.isCompleted).length,
    );
    final completedVolume = _exercises.fold<double>(
      0.0,
      (s, b) => s + b.toModel().completedVolumeKg,
    );

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      appBar: AppBar(
        title: Text(strings.logWorkoutTitle),
        actions: [
          TextButton(
            key: const ValueKey<String>('session_discard_btn'),
            onPressed: canEdit ? () => _discardSession(strings) : null,
            child: Text(
              strings.discardSessionButton,
              style: const TextStyle(color: AppColors.secondaryGray),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (session != null) ...[
                _ActiveSessionControlCard(
                  session: session,
                  nowUtc: _nowUtc,
                  completedSets: completedSets,
                  totalSets: totalSets,
                  completedVolumeKg: completedVolume,
                  exerciseCount: _exercises.length,
                  strings: strings,
                  formatElapsed: _formatElapsed,
                  onTogglePause: !canEdit
                      ? null
                      : () async {
                          final notifier = ref.read(
                            activeWorkoutSessionProvider.notifier,
                          );
                          if (session.isRunning) {
                            await notifier.pauseSession();
                          } else {
                            await notifier.resumeSession();
                          }
                          if (mounted) {
                            setState(() => _nowUtc = DateTime.now().toUtc());
                          }
                        },
                ),
                const SizedBox(height: 8),
              ],
              if (_errorMessage != null) ...[
                IronErrorBanner(message: _errorMessage!),
                const SizedBox(height: 10),
              ],
              if (hasTemplateError) ...[
                IronErrorBanner(
                  message: _missingTemplateExercises.isEmpty
                      ? strings.templateLoadError
                      : strings.templateMissingExercises(
                          _missingTemplateExercises
                              .map(
                                (spec) => spec.displayName(
                                  isArabic: strings.isArabic,
                                ),
                              )
                              .join(', '),
                        ),
                  retryLabel: strings.retry,
                  onRetry: () => _initFromTemplate(widget.initialTemplate!),
                ),
                const SizedBox(height: 10),
              ],
              IronCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    IronTactile(
                      enabled: canEdit,
                      pressedScale: 0.98,
                      child: InkWell(
                        onTap: canEdit ? _pickDate : null,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.nearBlack,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.subtleBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: AppColors.kiwiLime,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                strings.workoutDateLabel,
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.secondaryGray,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    _formatDateIso(_selectedDate),
                                    textAlign: TextAlign.end,
                                    style: textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.edit_calendar_outlined,
                                size: 16,
                                color: AppColors.secondaryGray,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    IronTextField(
                      controller: _notesController,
                      label: strings.workoutNotesLabel,
                      hint: strings.workoutNotesHint,
                      enabled: canEdit,
                      maxLines: 1,
                      onChanged: (value) {
                        ref
                            .read(activeWorkoutSessionProvider.notifier)
                            .setNotes(value);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              RestTimerCard(
                strings: strings,
                vibrationEnabled: settings.restVibrationEnabled,
                flashEnabled: settings.restFlashEnabled,
                soundCueEnabled: settings.restSoundCueEnabled,
              ),
              const SizedBox(height: 8),
              if (_isResolvingInitial)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: IronLoader(message: strings.loading),
                )
              else if (_exercises.isEmpty && !hasTemplateError)
                IronCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.kiwiLime.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.kiwiLime.withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Icon(
                          Icons.fitness_center_rounded,
                          color: AppColors.kiwiLime,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.noExercisesAddedTitle,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              strings.noExercisesAddedSubtitle,
                              maxLines: 2,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.secondaryGray,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (var i = 0; i < _exercises.length; i++) ...[
                  _ExerciseLogCard(
                    block: _exercises[i],
                    strings: strings,
                    settings: settings,
                    enabled: !_isSubmitting,
                    isFavorite: favoriteIds.contains(_exercises[i].exercise.id),
                    onToggleFavorite: () =>
                        _toggleFavorite(_exercises[i].exercise, strings),
                    onReplaceExercise: () =>
                        _replaceExerciseBlock(_exercises[i], strings),
                    onRemoveExercise: () => _removeExerciseBlock(i, strings),
                    onAddSet: () => _addSetRow(_exercises[i]),
                    onRemoveSet: (setIdx) =>
                        _removeSetRow(_exercises[i], setIdx, strings),
                    onToggleSetCompleted: (setIdx) =>
                        _toggleSetCompleted(_exercises[i], setIdx, strings),
                    onEditSetTarget: (setIdx) =>
                        _editSetTarget(_exercises[i], setIdx, strings),
                    onSetFieldsChanged: () {
                      setState(() {});
                      ref
                          .read(activeWorkoutSessionProvider.notifier)
                          .startIfIdle();
                      _syncSessionExercises();
                    },
                    onSetFieldBlur: (setIdx) {
                      if (setIdx >= 0 && setIdx < _exercises[i].sets.length) {
                        _validateRowOnBlur(_exercises[i].sets[setIdx], strings);
                      }
                    },
                    onPrefillLastSession: () =>
                        _handlePrefillLastSession(_exercises[i], strings),
                  ),
                  const SizedBox(height: 12),
                ],
              const SizedBox(height: 8),
              IronButton(
                label: strings.addExerciseButton,
                icon: Icons.add_rounded,
                variant: IronButtonVariant.secondary,
                expanded: true,
                height: 44,
                onPressed: canEdit && session != null
                    ? () => _openExercisePicker(strings)
                    : null,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.charcoal,
          border: Border(
            top: BorderSide(color: AppColors.subtleBorder, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: IronButton(
              label: strings.saveWorkoutButton,
              icon: Icons.check_rounded,
              expanded: true,
              isLoading: _isSubmitting,
              onPressed: canEdit && session != null
                  ? () => _submitWorkout(strings)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveSessionControlCard extends StatelessWidget {
  const _ActiveSessionControlCard({
    required this.session,
    required this.nowUtc,
    required this.completedSets,
    required this.totalSets,
    required this.completedVolumeKg,
    required this.exerciseCount,
    required this.strings,
    required this.formatElapsed,
    required this.onTogglePause,
  });

  final ActiveWorkoutSession session;
  final DateTime nowUtc;
  final int completedSets;
  final int totalSets;
  final double completedVolumeKg;
  final int exerciseCount;
  final AppStrings strings;
  final String Function(Duration) formatElapsed;
  final VoidCallback? onTogglePause;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isRunning = session.isRunning;
    final isPaused = session.isPaused;
    final activeElapsed = session.activeElapsedAt(nowUtc);
    final pausedElapsed = session.pausedElapsedAt(nowUtc);
    final accent = isRunning ? AppColors.kiwiLime : AppColors.electricBlue;

    return IronCard(
      padding: const EdgeInsets.all(14),
      borderColor: accent.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isRunning
                          ? strings.sessionStatusRunning
                          : (isPaused
                                ? strings.sessionStatusPaused
                                : strings.sessionStatusReady),
                      style: textTheme.labelSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        formatElapsed(activeElapsed),
                        key: const ValueKey<String>('session_elapsed_text'),
                        style: textTheme.titleLarge?.copyWith(
                          color: AppColors.offWhite,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (pausedElapsed.inSeconds > 0)
                      Text(
                        strings.pausedDurationLabel(
                          formatElapsed(pausedElapsed),
                        ),
                        key: const ValueKey<String>('session_paused_text'),
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                  ],
                ),
              ),
              IronButton(
                key: const ValueKey<String>('session_pause_resume_btn'),
                label: isRunning
                    ? strings.pauseSessionButton
                    : (isPaused
                          ? strings.resumeSessionButton
                          : strings.startSessionButton),
                icon: isRunning
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                variant: isRunning
                    ? IronButtonVariant.secondary
                    : IronButtonVariant.primary,
                height: 38,
                onPressed: onTogglePause,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SessionSummaryChip(
                  label: strings.sessionSummaryCompletedSets,
                  value: '$completedSets / $totalSets',
                  accentColor: AppColors.kiwiLime,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SessionSummaryChip(
                  label: strings.sessionSummaryVolume,
                  value:
                      '${formatWeightValue(completedVolumeKg)} ${strings.unitKg}',
                  accentColor: AppColors.electricBlue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SessionSummaryChip(
                  label: strings.workoutsTabExercises,
                  value: '$exerciseCount',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SessionSummaryChip extends StatelessWidget {
  const _SessionSummaryChip({
    required this.label,
    required this.value,
    this.accentColor = AppColors.offWhite,
  });

  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              maxLines: 1,
              style: textTheme.labelLarge?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              maxLines: 1,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryGray,
                fontSize: 10.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseLogCard extends StatelessWidget {
  const _ExerciseLogCard({
    required this.block,
    required this.strings,
    required this.settings,
    required this.enabled,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onReplaceExercise,
    required this.onRemoveExercise,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onToggleSetCompleted,
    required this.onEditSetTarget,
    required this.onSetFieldsChanged,
    required this.onSetFieldBlur,
    required this.onPrefillLastSession,
  });

  final _ExerciseBlockDraft block;
  final AppStrings strings;
  final AppSettings settings;
  final bool enabled;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onReplaceExercise;
  final VoidCallback onRemoveExercise;
  final VoidCallback onAddSet;
  final ValueChanged<int> onRemoveSet;
  final ValueChanged<int> onToggleSetCompleted;
  final ValueChanged<int> onEditSetTarget;
  final VoidCallback onSetFieldsChanged;
  final ValueChanged<int> onSetFieldBlur;
  final VoidCallback onPrefillLastSession;

  void _nudgeWeight(TextEditingController controller, double delta) {
    final current = double.tryParse(controller.text.trim()) ?? 0.0;
    final next = (current + delta).clamp(0.5, 1000.0);
    controller.text = settings.formatWeight(next);
    onSetFieldsChanged();
  }

  String? _validateWeight(String? value) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || !MetricLimits.load(parsed)) {
      return strings.weightRangeError;
    }
    return null;
  }

  String? _validateReps(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 1 || parsed > 30) {
      return strings.repsRangeError;
    }
    return null;
  }

  String _formatTargetText(_SetRowDraft set) {
    final w = set.plannedWeightKg;
    final r = set.plannedReps;
    if (w != null && r != null) {
      return '${settings.formatWeight(w)} ${strings.unitKg} × $r';
    }
    if (r != null) {
      return '$r ${strings.repsInputLabel}';
    }
    if (w != null) {
      return '${settings.formatWeight(w)} ${strings.unitKg}';
    }
    return strings.plannedBadgeLabel;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final last = block.lastSession;

    return IronCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Directionality(
                      textDirection:
                          strings.isArabic && block.exercise.nameAr != null
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      child: Text(
                        block.exercise.localizedName(strings.isArabic),
                        textAlign: TextAlign.start,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        IronMetaPill(
                          label: strings.translateMuscle(
                            block.exercise.muscleGroup,
                          ),
                          accentColor: AppColors.kiwiLime,
                        ),
                        IronMetaPill(
                          label:
                              '${block.sets.where((s) => s.isCompleted).length}/${block.sets.length}',
                          accentColor: AppColors.electricBlue,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: strings.toggleFavoriteTooltip,
                onPressed: enabled ? onToggleFavorite : null,
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 19,
                ),
                color: isFavorite
                    ? AppColors.kiwiLime
                    : AppColors.secondaryGray,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                key: ValueKey<String>('replace_exercise_${block.blockId}'),
                tooltip: strings.replaceExerciseTooltip,
                onPressed: enabled ? onReplaceExercise : null,
                icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                color: AppColors.electricBlue,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: strings.removeExerciseTooltip,
                onPressed: enabled ? onRemoveExercise : null,
                icon: const Icon(Icons.close_rounded, size: 20),
                color: AppColors.secondaryGray,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (block.isLoadingLastSession)
            Text(
              strings.loadingLastSession,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            )
          else if (last != null && last.hasHistory)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.nearBlack,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.electricBlue.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.history_rounded,
                    size: 16,
                    color: AppColors.electricBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.lastSessionDateHint(last.date ?? ''),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.offWhite,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: enabled ? onPrefillLastSession : null,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.kiwiLime,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(strings.prefillLastSessionAction),
                  ),
                ],
              ),
            )
          else
            Text(
              strings.noPreviousSessionHint,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
          const SizedBox(height: 12),
          for (var i = 0; i < block.sets.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: block.sets[i].isCompleted
                    ? AppColors.kiwiLime.withValues(alpha: 0.06)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: block.sets[i].isCompleted
                      ? AppColors.kiwiLime.withValues(alpha: 0.5)
                      : AppColors.subtleBorder.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: InkWell(
                          key: ValueKey<String>(
                            'edit_target_${block.exercise.id}_$i',
                          ),
                          onTap: enabled ? () => onEditSetTarget(i) : null,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.nearBlack,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.electricBlue.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.track_changes_rounded,
                                  size: 12,
                                  color: AppColors.electricBlue,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    strings.plannedTargetLabel(
                                      _formatTargetText(block.sets[i]),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.electricBlue,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: block.sets[i].isCompleted
                              ? AppColors.kiwiLime.withValues(alpha: 0.16)
                              : AppColors.nearBlack,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          block.sets[i].isCompleted
                              ? strings.completedBadgeLabel
                              : strings.plannedBadgeLabel,
                          style: textTheme.labelSmall?.copyWith(
                            color: block.sets[i].isCompleted
                                ? AppColors.kiwiLime
                                : AppColors.secondaryGray,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 30,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.nearBlack,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: block.sets[i].isCompleted
                                ? AppColors.kiwiLime
                                : AppColors.subtleBorder,
                          ),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.kiwiLime,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Focus(
                                  onFocusChange: (hasFocus) {
                                    if (!hasFocus) onSetFieldBlur(i);
                                  },
                                  child: TextFormField(
                                    key: ValueKey<String>(
                                      'weight_${block.exercise.id}_$i',
                                    ),
                                    controller: block.sets[i].weightController,
                                    enabled: enabled,
                                    onChanged: (_) {
                                      if (block.sets[i].validationError !=
                                          null) {
                                        block.sets[i].validationError = null;
                                      }
                                      onSetFieldsChanged();
                                    },
                                    textDirection: TextDirection.ltr,
                                    textAlign: TextAlign.center,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      const NumericInput(),
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[0-9.]'),
                                      ),
                                    ],
                                    validator: _validateWeight,
                                    decoration: InputDecoration(
                                      errorStyle: const TextStyle(
                                        fontSize: 0,
                                        height: 0.01,
                                      ),
                                      errorMaxLines: 1,
                                      label: Directionality(
                                        textDirection: Directionality.of(
                                          context,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            strings.weightKgInputLabel,
                                            maxLines: 1,
                                          ),
                                        ),
                                      ),
                                      hintText:
                                          block.sets[i].plannedWeightKg != null
                                          ? settings.formatWeight(
                                              block.sets[i].plannedWeightKg!,
                                            )
                                          : '60',
                                    ),
                                  ),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 14,
                                ),
                                child: Text(
                                  '×',
                                  style: TextStyle(
                                    color: AppColors.secondaryGray,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Focus(
                                  onFocusChange: (hasFocus) {
                                    if (!hasFocus) onSetFieldBlur(i);
                                  },
                                  child: TextFormField(
                                    key: ValueKey<String>(
                                      'reps_${block.exercise.id}_$i',
                                    ),
                                    controller: block.sets[i].repsController,
                                    enabled: enabled,
                                    onChanged: (_) {
                                      if (block.sets[i].validationError !=
                                          null) {
                                        block.sets[i].validationError = null;
                                      }
                                      onSetFieldsChanged();
                                    },
                                    textDirection: TextDirection.ltr,
                                    textAlign: TextAlign.center,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      const NumericInput(),
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    validator: _validateReps,
                                    decoration: InputDecoration(
                                      errorStyle: const TextStyle(
                                        fontSize: 0,
                                        height: 0.01,
                                      ),
                                      errorMaxLines: 1,
                                      label: Directionality(
                                        textDirection: Directionality.of(
                                          context,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            strings.repsInputLabel,
                                            maxLines: 1,
                                          ),
                                        ),
                                      ),
                                      hintText:
                                          block.sets[i].plannedReps != null
                                          ? '${block.sets[i].plannedReps}'
                                          : '10',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        key: ValueKey<String>(
                          'complete_set_${block.exercise.id}_$i',
                        ),
                        tooltip: strings.markSetCompletedTooltip,
                        onPressed: enabled
                            ? () => onToggleSetCompleted(i)
                            : null,
                        icon: Icon(
                          block.sets[i].isCompleted
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                        ),
                        color: block.sets[i].isCompleted
                            ? AppColors.kiwiLime
                            : AppColors.secondaryGray,
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        tooltip: strings.removeSetTooltip,
                        onPressed: enabled && block.sets.length > 1
                            ? () => onRemoveSet(i)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                        color: block.sets.length > 1
                            ? AppColors.secondaryGray
                            : AppColors.subtleBorder,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  if (block.sets[i].validationError != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.errorRed.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.errorRed.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.errorRed,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              block.sets[i].validationError!,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.errorRed,
                                fontWeight: FontWeight.w600,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 38),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: strings.isArabic
                                ? 'ملاحظات المجموعة'
                                : 'Set feedback',
                            icon: Icon(
                              Icons.tune_rounded,
                              color:
                                  block.sets[i].setType != null ||
                                      block.sets[i].rir != null ||
                                      block.sets[i].techniqueOk != null ||
                                      block.sets[i].painReported != null
                                  ? AppColors.kiwiLime
                                  : AppColors.secondaryGray,
                            ),
                            onPressed: enabled
                                ? () async {
                                    final row = block.sets[i];
                                    final feedback =
                                        await showAtesSetFeedbackDialog(
                                          context,
                                          strings,
                                          row.toModel(),
                                        );
                                    if (!context.mounted ||
                                        feedback == null ||
                                        !block.sets.contains(row)) {
                                      return;
                                    }
                                    row.rir = feedback.rir;
                                    row.setType = feedback.setType;
                                    row.techniqueOk = feedback.techniqueOk;
                                    row.painReported = feedback.painReported;
                                    onSetFieldsChanged();
                                  }
                                : null,
                          ),
                          _WeightStepButton(
                            label:
                                '-${settings.formatWeight(settings.weightStepKg)}',
                            enabled: enabled,
                            onTap: () => _nudgeWeight(
                              block.sets[i].weightController,
                              -settings.weightStepKg,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _WeightStepButton(
                            label:
                                '+${settings.formatWeight(settings.weightStepKg)}',
                            enabled: enabled,
                            onTap: () => _nudgeWeight(
                              block.sets[i].weightController,
                              settings.weightStepKg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IronTactile(
              enabled: enabled,
              pressedScale: 0.96,
              child: TextButton.icon(
                onPressed: enabled ? onAddSet : null,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(strings.addSetButton),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeightStepButton extends StatelessWidget {
  const _WeightStepButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IronTactile(
      enabled: enabled,
      pressedScale: 0.94,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.nearBlack,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.subtleBorder),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: enabled ? AppColors.offWhite : AppColors.secondaryGray,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ),
      ),
    );
  }
}

class _ExercisePickerSheet extends ConsumerStatefulWidget {
  const _ExercisePickerSheet({required this.strings});

  final AppStrings strings;

  @override
  ConsumerState<_ExercisePickerSheet> createState() =>
      _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends ConsumerState<_ExercisePickerSheet> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<Exercise> _items = const <Exercise>[];
  String? _selectedMuscle;
  String? _selectedEquipment;
  bool _favoritesOnly = false;
  bool _isLoading = true;
  Object? _error;

  bool get _hasActiveFilters =>
      _searchController.text.trim().isNotEmpty ||
      _selectedMuscle != null ||
      _selectedEquipment != null;

  @override
  void initState() {
    super.initState();
    _loadExercises();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    if (_favoritesOnly) {
      setState(() {});
      return;
    }
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _loadExercises);
  }

  void _toggleMuscle(String? muscle) {
    final next = _selectedMuscle == muscle ? null : muscle;
    setState(() => _selectedMuscle = next);
    if (!_favoritesOnly) {
      _debounce?.cancel();
      _loadExercises();
    }
  }

  void _toggleEquipment(String? equipment) {
    final next = _selectedEquipment == equipment ? null : equipment;
    setState(() => _selectedEquipment = next);
    if (!_favoritesOnly) {
      _debounce?.cancel();
      _loadExercises();
    }
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedMuscle = null;
      _selectedEquipment = null;
    });
    if (!_favoritesOnly) {
      _debounce?.cancel();
      _loadExercises();
    }
  }

  Future<void> _loadExercises() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await ref
          .read(exerciseRepositoryProvider)
          .listExercises(
            q: _searchController.text,
            muscle: _selectedMuscle,
            equipment: _selectedEquipment,
            limit: 50,
            offset: 0,
          );
      if (!mounted) return;
      ref.read(exerciseNameCacheProvider.notifier).seedExercises(results);
      setState(() {
        _items = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _isLoading = false;
      });
    }
  }

  List<Exercise> _filterFavorites(List<Exercise> favorites) {
    final q = _searchController.text.trim().toLowerCase();
    return favorites
        .where((e) {
          if (q.isNotEmpty &&
              !e.name.toLowerCase().contains(q) &&
              !(e.nameAr?.contains(q) ?? false)) {
            return false;
          }
          if (_selectedMuscle != null &&
              e.muscleGroup.toLowerCase() != _selectedMuscle!.toLowerCase()) {
            return false;
          }
          if (_selectedEquipment != null &&
              (e.equipment ?? '').toLowerCase() !=
                  _selectedEquipment!.toLowerCase()) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final textTheme = Theme.of(context).textTheme;
    final favorites = ref.watch(exerciseFavoritesProvider);
    final favoriteIds = ref.watch(favoriteExerciseIdsProvider);
    final displayedItems = _favoritesOnly
        ? _filterFavorites(favorites)
        : _items;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.subtleBorder,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.pickExerciseModalTitle,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.secondaryGray,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      cursorColor: AppColors.kiwiLime,
                      decoration: InputDecoration(
                        hintText: strings.searchExercisesHint,
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.secondaryGray,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  _onSearchChanged('');
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.secondaryGray,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () =>
                        setState(() => _favoritesOnly = !_favoritesOnly),
                    borderRadius: BorderRadius.circular(18),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: _favoritesOnly
                            ? AppColors.kiwiLime.withValues(alpha: 0.16)
                            : AppColors.nearBlack,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _favoritesOnly
                              ? AppColors.kiwiLime
                              : AppColors.subtleBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _favoritesOnly
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 16,
                            color: _favoritesOnly
                                ? AppColors.kiwiLime
                                : AppColors.secondaryGray,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            strings.favoritesFilterLabel,
                            style: textTheme.labelMedium?.copyWith(
                              color: _favoritesOnly
                                  ? AppColors.kiwiLime
                                  : AppColors.offWhite,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ExerciseFilterChipStrip(
              items: <({String? key, String label})>[
                (key: null, label: strings.allMusclesFilter),
                for (final muscle in kExerciseMuscleFilters)
                  (key: muscle, label: strings.translateMuscle(muscle)),
              ],
              selectedKey: _selectedMuscle,
              onSelect: _toggleMuscle,
            ),
            const SizedBox(height: 8),
            ExerciseFilterChipStrip(
              items: <({String? key, String label})>[
                (key: null, label: strings.allEquipmentFilter),
                for (final equipment in kExerciseEquipmentFilters)
                  (
                    key: equipment,
                    label: strings.translateEquipment(equipment),
                  ),
              ],
              selectedKey: _selectedEquipment,
              onSelect: _toggleEquipment,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: !_favoritesOnly && _isLoading
                  ? IronLoader(message: strings.loading)
                  : !_favoritesOnly && _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          IronErrorBanner(
                            message: _error is ApiException
                                ? (_error as ApiException).localizedMessage(
                                    strings,
                                  )
                                : strings.errorForStatus(null),
                          ),
                          const SizedBox(height: 12),
                          IronButton(
                            label: strings.retry,
                            variant: IronButtonVariant.secondary,
                            onPressed: _loadExercises,
                          ),
                        ],
                      ),
                    )
                  : displayedItems.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _favoritesOnly && favorites.isEmpty
                                  ? strings.favoritesEmptyTitle
                                  : strings.noExercisesFoundTitle,
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.secondaryGray,
                              ),
                            ),
                            if (_hasActiveFilters) ...[
                              const SizedBox(height: 12),
                              IronButton(
                                label: strings.clearFilters,
                                variant: IronButtonVariant.secondary,
                                onPressed: _clearFilters,
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      cacheExtent: 320,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      itemCount: displayedItems.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final exercise = displayedItems[index];
                        final isFav = favoriteIds.contains(exercise.id);
                        return IronCard(
                          onTap: () => Navigator.of(context).pop(exercise),
                          backgroundColor: AppColors.nearBlack,
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              ExerciseThumbnail(
                                url: exercise.thumbnailUrl,
                                size: 46,
                                borderRadius: 10,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Directionality(
                                      textDirection:
                                          strings.isArabic &&
                                              exercise.nameAr != null
                                          ? TextDirection.rtl
                                          : TextDirection.ltr,
                                      child: Text(
                                        exercise.localizedName(
                                          strings.isArabic,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        IronMetaPill(
                                          label: strings.translateMuscle(
                                            exercise.muscleGroup,
                                          ),
                                          accentColor: AppColors.kiwiLime,
                                        ),
                                        if (exercise.equipment != null &&
                                            exercise.equipment!.isNotEmpty)
                                          IronMetaPill(
                                            label: strings.translateEquipment(
                                              exercise.equipment,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: strings.toggleFavoriteTooltip,
                                onPressed: () async {
                                  final wasFav = favoriteIds.contains(
                                    exercise.id,
                                  );
                                  await ref
                                      .read(exerciseFavoritesProvider.notifier)
                                      .toggleFavorite(exercise);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          wasFav
                                              ? strings
                                                    .removedFromFavoritesMessage
                                              : strings.addedToFavoritesMessage,
                                        ),
                                      ),
                                    );
                                },
                                icon: Icon(
                                  isFav
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 19,
                                ),
                                color: isFav
                                    ? AppColors.kiwiLime
                                    : AppColors.secondaryGray,
                                visualDensity: VisualDensity.compact,
                              ),
                              const Icon(
                                Icons.add_circle_outline_rounded,
                                color: AppColors.kiwiLime,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _EditSetTargetDialog extends StatefulWidget {
  const _EditSetTargetDialog({
    required this.initialWeightText,
    required this.initialRepsText,
    required this.strings,
  });

  final String initialWeightText;
  final String initialRepsText;
  final AppStrings strings;

  @override
  State<_EditSetTargetDialog> createState() => _EditSetTargetDialogState();
}

class _EditSetTargetDialogState extends State<_EditSetTargetDialog> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _repsCtrl;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(text: widget.initialWeightText);
    _repsCtrl = TextEditingController(text: widget.initialRepsText);
  }

  @override
  void dispose() {
    _repsCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final nextWeight = double.tryParse(_weightCtrl.text.trim());
      final nextReps = int.tryParse(_repsCtrl.text.trim());
      Navigator.of(context).pop((weightKg: nextWeight, reps: nextReps));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    return AlertDialog(
      backgroundColor: AppColors.charcoal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.subtleBorder),
      ),
      title: Text(
        strings.editTargetDialogTitle,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const ValueKey<String>('edit_target_weight_field'),
              controller: _weightCtrl,
              textDirection: TextDirection.ltr,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                const NumericInput(),
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              validator: (v) {
                final raw = (v ?? '').trim();
                if (raw.isEmpty) return null;
                final parsed = double.tryParse(raw);
                if (parsed == null || !MetricLimits.load(parsed)) {
                  return strings.weightRangeError;
                }
                return null;
              },
              decoration: InputDecoration(
                labelText: strings.targetWeightOptionalLabel,
                hintText: '80',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey<String>('edit_target_reps_field'),
              controller: _repsCtrl,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.number,
              inputFormatters: [
                const NumericInput(),
                FilteringTextInputFormatter.digitsOnly,
              ],
              validator: (v) {
                final raw = (v ?? '').trim();
                if (raw.isEmpty) return null;
                final parsed = int.tryParse(raw);
                if (parsed == null || parsed < 1 || parsed > 30) {
                  return strings.repsRangeError;
                }
                return null;
              },
              decoration: InputDecoration(
                labelText: strings.targetRepsLabel,
                hintText: '8',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            strings.cancel,
            style: const TextStyle(color: AppColors.offWhite),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            strings.save,
            style: const TextStyle(
              color: AppColors.kiwiLime,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
