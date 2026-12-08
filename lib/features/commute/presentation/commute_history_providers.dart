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

final commuteHistoryAlertEventsProvider =
    StreamProvider.family<
      List<QueryDocumentSnapshot<Map<String, dynamic>>>,
      ({String userId, String commuteId})
    >((ref, key) {
      return ref
          .watch(commuteHistoryRepositoryProvider)
          .watchAlertEvents(key.userId, key.commuteId);
    });
