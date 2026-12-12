import 'package:pandora_actions/core/errors/app_failure.dart';

enum AnnotationTarget { task, journal }

class TagLabel {
  const TagLabel(this.id, this.content, this.hex);
  @override
  bool operator ==(Object other) =>
      other is TagLabel &&
      id == other.id &&
      content == other.content &&
      hex == other.hex;
  @override
  int get hashCode => Object.hash(id, content, hex);
  final int id;
  final String content;
  final String hex;
}

class TargetComment {
  const TargetComment({
    required this.id,
    required this.body,
    required this.author,
    required this.createdAt,
  });
  final int id;
  final String body;
  final String author;
  final DateTime createdAt;
}

class AnnotationPage<T> {
  const AnnotationPage(this.items, this.last);
  final List<T> items;
  final bool last;
}

abstract interface class AnnotationRepository {
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  );
  Future<TargetComment> publish(AnnotationTarget type, int id, String body);
  Future<AnnotationPage<TagLabel>> tags(int page);
  Future<List<TagLabel>> selected(AnnotationTarget type, int id);
  Future<bool> editable(AnnotationTarget type, int id);
  Future<List<TagLabel>> mark(AnnotationTarget type, int id, int tag, bool add);
  Future<TagLabel> saveTag(int? id, String name, String hex);
  Future<void> deleteTag(int id);
}

String annotationFailure(Object error) =>
    error is AppFailure ? error.userMessage : '当前操作未完成，请稍后重试。';

abstract interface class TargetTagOrderRepository {
  Future<List<TagLabel>> reorder(AnnotationTarget type, int id, List<int> tags);
}
