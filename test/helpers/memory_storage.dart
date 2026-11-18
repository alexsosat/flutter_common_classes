import 'dart:convert';

import 'package:hydrated_bloc/hydrated_bloc.dart';

/// JSON round-tripping mirrors the constraints of disk storage.
class MemoryStorage implements Storage {
  final values = <String, dynamic>{};

  @override
  dynamic read(String key) => values[key];

  @override
  Future<void> write(String key, dynamic value) async {
    values[key] = jsonDecode(jsonEncode(value));
  }

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> clear() async => values.clear();

  @override
  Future<void> close() async {}
}
