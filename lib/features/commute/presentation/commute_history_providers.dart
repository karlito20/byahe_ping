import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/commute_history_repository.dart';

final commuteHistoryRepositoryProvider = Provider<CommuteHistoryRepository>((
  ref,
) {
  return CommuteHistoryRepository(FirebaseFirestore.instance);
});

final commuteHistoryProvider =
    StreamProvider.family<
      List<QueryDocumentSnapshot<Map<String, dynamic>>>,
      String
    >((ref, userId) {
      return ref.watch(commuteHistoryRepositoryProvider).watchHistory(userId);
    });
