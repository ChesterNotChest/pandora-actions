import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/shared/avatar/avatar_picker.dart';
import 'package:pandora_actions/shared/avatar/avatar_repository.dart';

/// 真实 PNG 测试图（160×160）；用于 Image.memory 与截图，不是伪造文件头。
Uint8List testAvatarPng() =>
    File('test/fixtures/avatar_sample.png').readAsBytesSync();

class FakeAvatarRepository implements AvatarRepository {
  FakeAvatarRepository({
    this.currentUserId = '7',
    Map<String, Uint8List?>? data,
  }) : data = data ?? <String, Uint8List?>{};

  final String currentUserId;
  final Map<String, Uint8List?> data;

  Object? readError;
  Object? uploadError;
  Completer<void>? uploadGate;
  int readCalls = 0;
  int uploadCalls = 0;
  Uint8List? lastUploaded;
  final List<String> readIds = <String>[];
  final ChangeNotifier _updates = ChangeNotifier();

  @override
  Listenable get updates => _updates;

  @override
  Future<Uint8List?> read(String userId, {bool refresh = false}) async {
    readCalls++;
    readIds.add('$userId:${refresh ? 'refresh' : 'cached'}');
    if (readError != null) throw readError!;
    return data[userId];
  }

  @override
  Future<Uint8List> uploadOwn(Uint8List bytes) async {
    uploadCalls++;
    lastUploaded = bytes;
    final Completer<void>? gate = uploadGate;
    if (gate != null) await gate.future;
    if (uploadError != null) throw uploadError!;
    final Uint8List stored = testAvatarPng();
    data[currentUserId] = stored;
    return stored;
  }

  @override
  void put(String userId, Uint8List bytes) {
    data[userId] = Uint8List.fromList(bytes);
    _updates.notifyListeners();
  }

  @override
  void invalidate(String userId) {
    if (data.remove(userId) != null) _updates.notifyListeners();
  }
}

class FakeAvatarPicker implements AvatarPicker {
  PickedAvatar? next;
  Object? error;
  Completer<void>? gate;
  int calls = 0;

  @override
  Future<PickedAvatar?> pick() async {
    calls++;
    final Completer<void>? pending = gate;
    if (pending != null) await pending.future;
    if (error != null) throw error!;
    return next;
  }
}
