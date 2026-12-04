import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/water_repository.dart';
import '../../auth/application/auth_provider.dart';

final waterDayProvider = FutureProvider.autoDispose.family<WaterDay?, String>((
  ref,
  date,
) {
  final userId = ref.watch(authProvider.select((state) => state.user?.id));
  if (userId == null) return null;
  return ref.watch(waterRepositoryProvider).day(date);
});
