import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/account_repository.dart';

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(FirebaseFirestore.instance);
});

final accountDisplayNameProvider = StreamProvider.family<String?, String>((
  ref,
  userId,
) {
  return ref.watch(accountRepositoryProvider).watchDisplayName(userId);
});
