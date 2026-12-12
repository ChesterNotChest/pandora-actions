import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/api/generated/openapi.enums.swagger.dart'
    as enums;
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../annotation_repository.dart';

class AnnotationApiRepository
    implements AnnotationRepository, TargetTagOrderRepository {
  AnnotationApiRepository(this.api);
  final FieldApi api;
  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) async {
    final raw = await api.invoke(
      (c, a) => c.apiCommentsGet(
        authorization: a,
        targetId: id,
        page: page,
        size: 20,
        targetType: type == AnnotationTarget.task
            ? enums.ApiCommentsGetTargetType.task
            : enums.ApiCommentsGetTargetType.journal,
      ),
    );
    final data = FieldApiMapping.mapOf(raw, '评论分页');
    return AnnotationPage(
      FieldApiMapping.decodeItems(
        data,
        gen.CommentView.fromJson,
        '评论',
      ).map(_comment).toList(),
      FieldApiMapping.lastOf(data['last'], 'last'),
    );
  }

  @override
  Future<TargetComment> publish(
    AnnotationTarget type,
    int id,
    String body,
  ) async {
    final raw = await api.invoke(
      (c, a) => c.apiCommentsPost(
        authorization: a,
        body: gen.CommentWrite(
          comment: body,
          targetId: id,
          targetType: type == AnnotationTarget.task
              ? enums.CommentWriteTargetType.task
              : enums.CommentWriteTargetType.journal,
        ),
      ),
    );
    return _comment(
      FieldApiMapping.decode(raw, gen.CommentView.fromJson, '评论'),
    );
  }

  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async {
    final raw = await api.invoke(
      (c, a) => c.apiTagsGet(authorization: a, page: page, size: 20),
    );
    final data = FieldApiMapping.mapOf(raw, '标签分页');
    return AnnotationPage(
      FieldApiMapping.decodeItems(
        data,
        gen.TagView.fromJson,
        '标签',
      ).map(_tag).toList(),
      FieldApiMapping.lastOf(data['last'], 'last'),
    );
  }

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) async {
    final raw = await api.invoke(
      (c, a) => c.apiTargetsTargetTypeTargetIdTagsGet(
        authorization: a,
        targetId: id,
        targetType: type == AnnotationTarget.task
            ? enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType.task
            : enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType.journal,
      ),
    );
    return FieldApiMapping.decodeList(
      raw ?? const [],
      gen.TagView.fromJson,
      '已选标签',
    ).map(_tag).toList();
  }

  @override
  Future<List<TagLabel>> reorder(
    AnnotationTarget type,
    int id,
    List<int> tags,
  ) async {
    final raw = await api.invoke(
      (client, auth) => client.apiTargetsTargetTypeTargetIdTagsOrderPut(
        authorization: auth,
        targetId: id,
        targetType: type == AnnotationTarget.task
            ? enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType.task
            : enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType.journal,
        body: gen.TagOrderRequest(tagIds: tags),
      ),
    );
    return FieldApiMapping.decodeList(
      raw ?? const [],
      gen.TagView.fromJson,
      '已选标签',
    ).map(_tag).toList();
  }

  @override
  Future<bool> editable(AnnotationTarget type, int id) async {
    final raw = await api.invoke(
      (c, a) => c.apiTargetsTargetTypeTargetIdTagEditableGet(
        authorization: a,
        targetId: id,
        targetType: type == AnnotationTarget.task
            ? enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType.task
            : enums
                  .ApiTargetsTargetTypeTargetIdTagEditableGetTargetType
                  .journal,
      ),
    );
    if (raw is! bool) {
      throw AppFailure.malformedResponse(developerDetail: '缺少标记编辑资格');
    }
    return raw;
  }

  @override
  Future<List<TagLabel>> mark(
    AnnotationTarget type,
    int id,
    int tag,
    bool add,
  ) async {
    final raw = add
        ? await api.invoke(
            (c, a) => c.apiTargetsTargetTypeTargetIdTagsTagIdPut(
              authorization: a,
              targetId: id,
              tagId: tag,
              targetType: type == AnnotationTarget.task
                  ? enums
                        .ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
                        .task
                  : enums
                        .ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
                        .journal,
            ),
          )
        : await api.invoke(
            (c, a) => c.apiTargetsTargetTypeTargetIdTagsTagIdDelete(
              authorization: a,
              targetId: id,
              tagId: tag,
              targetType: type == AnnotationTarget.task
                  ? enums
                        .ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
                        .task
                  : enums
                        .ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
                        .journal,
            ),
          );
    return FieldApiMapping.decodeList(
      raw ?? const [],
      gen.TagView.fromJson,
      '已选标签',
    ).map(_tag).toList();
  }

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) async {
    final body = gen.TagWrite(content: name, colorTagHex: hex);
    final raw = id == null
        ? await api.invoke(
            (c, a) => c.apiTagsPost(authorization: a, body: body),
          )
        : await api.invoke(
            (c, a) =>
                c.apiTagsTagIdPut(authorization: a, tagId: id, body: body),
          );
    return _tag(FieldApiMapping.decode(raw, gen.TagView.fromJson, '标签'));
  }

  @override
  Future<void> deleteTag(int id) async {
    await api.invoke(
      (c, a) => c.apiTagsTagIdDelete(authorization: a, tagId: id),
    );
  }

  static TagLabel _tag(gen.TagView value) {
    if (value.tagId == null ||
        value.content == null ||
        value.colorTagHex == null) {
      throw AppFailure.malformedResponse(developerDetail: '标签字段缺失');
    }
    return TagLabel(value.tagId!, value.content!, value.colorTagHex!);
  }

  static TargetComment _comment(gen.CommentView value) {
    if (value.commentId == null ||
        value.comment == null ||
        value.authorName == null ||
        value.createdAt == null) {
      throw AppFailure.malformedResponse(developerDetail: '评论字段缺失');
    }
    return TargetComment(
      id: value.commentId!,
      body: value.comment!,
      author: value.authorName!,
      createdAt: value.createdAt!,
    );
  }
}
