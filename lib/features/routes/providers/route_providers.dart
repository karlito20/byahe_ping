import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../commute/services/location_service.dart';
import '../data/open_route_service.dart';
import '../data/saved_routes_repository.dart';
import '../domain/route_plan.dart';

final openRouteServiceProvider = Provider<OpenRouteService>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return OpenRouteService(client: client);
});

final savedRoutesRepositoryProvider = Provider<SavedRoutesRepository>((ref) {
  return SavedRoutesRepository(FirebaseFirestore.instance);
});

final routeLocationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

final savedRoutesProvider = StreamProvider.family<List<SavedRoute>, String>((
  ref,
  userId,
) {
  return ref.watch(savedRoutesRepositoryProvider).watchRoutes(userId);
});
