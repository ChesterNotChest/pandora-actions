import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path_provider/path_provider.dart';

final _libc = DynamicLibrary.process();
final _open = _libc
    .lookupFunction<
      Int Function(Pointer<Utf8>, Int),
      int Function(Pointer<Utf8>, int)
    >('open');
final _flock = _libc
    .lookupFunction<Int Function(Int, Int), int Function(int, int)>('flock');
final _close = _libc.lookupFunction<Int Function(Int), int Function(int)>(
  'close',
);

Future<void Function()?> tryBackgroundNotificationLock(String owner) async {
  if (!Platform.isAndroid) return () {};
  final directory = await getApplicationSupportDirectory();
  final key = base64Url.encode(utf8.encode(owner));
  final file = await File('${directory.path}/notification-$key.lock').create();
  final path = file.path.toNativeUtf8();
  final int descriptor;
  try {
    const readWrite = 2;
    descriptor = _open(path, readWrite);
  } finally {
    malloc.free(path);
  }
  if (descriptor < 0) {
    throw FileSystemException('Cannot open poll lock', file.path);
  }
  const exclusiveNonBlocking = 2 | 4;
  if (_flock(descriptor, exclusiveNonBlocking) != 0) {
    _close(descriptor);
    return null;
  }
  return () {
    _close(descriptor);
  };
}
