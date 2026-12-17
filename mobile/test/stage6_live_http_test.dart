import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/data/models/intelligence.dart';
import 'package:iron_coach/data/models/workout.dart';
import 'package:iron_coach/data/repositories/ai_coach_repository.dart';
import 'package:iron_coach/data/repositories/intelligence_repository.dart';
import 'package:iron_coach/data/repositories/workout_repository.dart';

void main() {
  const enabled = bool.fromEnvironment('STAGE6_LIVE_API');
  test(
    'Flutter workout and recommendation repositories use the live local API',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      addTearDown(dio.close);
      final email =
          'stage6-dart-${DateTime.now().microsecondsSinceEpoch}@example.com';
      final random = Random.secure();
      final password = List.generate(
        28,
        (_) => random.nextInt(36).toRadixString(36),
      ).join();
      await dio.post(
        '/auth/register',
        data: {
          'email': email,
          'password': password,
          'age': 30,
          'accepted_terms': true,
        },
      );
      final login = await dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'username': email, 'password': password},
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      final token = login.data!['access_token'] as String;
      final client = ApiClient(
        tokenStorage: InMemoryTokenStorage(token),
        dio: dio,
      );
      final workouts = WorkoutRepository(client: client);
      final recommendations = IntelligenceRepository(client: client);
      final exercises = await client.get<List<dynamic>>(
        '/exercises',
        queryParameters: {'q': 'Barbell Bench Press'},
      );
      final exerciseId = ((exercises.data!.first as Map)['id'] as num).toInt();
      const assessment = RecordedProgressionRequest(
        weightKg: 60,
        incrementKg: 2.5,
        targetMin: 6,
        targetMax: 10,
        workingSets: 3,
      );
      expect(await recommendations.listRecommendations(exerciseId), isEmpty);
      final workSet = WorkoutSetCreate(
        exerciseId: exerciseId,
        weightKg: 60,
        reps: 10,
        setType: 'working',
        rir: 2,
        techniqueOk: true,
        painReported: false,
      );
      final warmup = WorkoutSetCreate(
        exerciseId: exerciseId,
        weightKg: 30,
        reps: 8,
        setType: 'warmup',
      );
      for (final days in [7, 0]) {
        final day = DateTime.now()
            .subtract(Duration(days: days))
            .toIso8601String()
            .substring(0, 10);
        final logged = await workouts.createWorkout(
          WorkoutCreate(date: day, sets: [warmup, workSet, workSet, workSet]),
        );
        expect(logged.sets.first.rir, isNull);
        expect(logged.sets.first.setType, 'warmup');
        expect(logged.sets.last.rir, 2);
        expect(logged.sets.last.techniqueOk, isTrue);
        expect(logged.sets.last.painReported, isFalse);
      }
      final first = await recommendations.saveRecommendation(
        exerciseId,
        assessment,
      );
      expect(first.recommendation.decision, 'increase_weight');
      expect(first.recommendation.recommendedWeightKg, 62.5);
      expect(first.recommendation.reason, isNotEmpty);
      expect(
        (await recommendations.recordFeedback(
          first.id,
          RecommendationFeedback.accepted,
        )).feedback,
        RecommendationFeedback.accepted,
      );
      final second = await recommendations.saveRecommendation(
        exerciseId,
        assessment,
      );
      await recommendations.recordFeedback(
        second.id,
        RecommendationFeedback.rejected,
      );
      expect(
        (await recommendations.listRecommendations(
          exerciseId,
        )).map((item) => item.feedback),
        [RecommendationFeedback.rejected, RecommendationFeedback.accepted],
      );
      expect(
        (await recommendations.listRecommendations(
          exerciseId,
          beforeId: second.id,
        )).single.id,
        first.id,
      );
      expect((await workouts.listWorkouts()).first.sets.last.weightKg, 60);
      final olderDate = DateTime.now()
          .subtract(const Duration(days: 14))
          .toIso8601String()
          .substring(0, 10);
      await workouts.createWorkout(
        WorkoutCreate(
          date: olderDate,
          sets: [
            WorkoutSetCreate(
              exerciseId: exerciseId,
              weightKg: 60,
              reps: 10,
              setType: 'working',
              rir: 2,
              techniqueOk: true,
              painReported: true,
            ),
          ],
        ),
      );
      final review = await recommendations.saveRecommendation(
        exerciseId,
        assessment,
      );
      expect(review.recommendation.decision, 'review');
      expect(review.recommendation.triggeredRules, ['PAIN_REPORTED']);
      expect(review.recommendation.recommendedWeightKg, isNull);
      final discussion = await AiCoachRepository(client: client).sendChat(
        message: 'Why did ATES ask me to review this workout?',
        recommendationId: review.id,
        lang: 'en',
      );
      expect(discussion.isMock, isTrue);
      final history = await recommendations.listRecommendations(exerciseId);
      expect(history.last.recommendation.recommendedWeightKg, 62.5);
    },
    skip: !enabled,
  );
}
