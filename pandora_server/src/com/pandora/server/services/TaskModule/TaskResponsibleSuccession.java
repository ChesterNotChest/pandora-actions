package com.pandora.server.services.TaskModule;

import com.pandora.server.services.*;

/**
 * B 提供给 C 的真实负责人顺延能力。
 *
 * <p>C 在组织/人事写入事务中调用本端口；实现只改任务负责人并追加一条不可变版本，
 * 不负责通知收件修正、审核流转或组织事实写入。调用者必须传入实际触发本次修正的
 * 有效操作者，用于版本审计；操作者无效时整个事务回滚。
 */
public interface TaskResponsibleSuccession {

    /** 本次调用的结果。 */
    record Result(long taskId, Outcome outcome,
                  Long previousResponsibleId, Long responsibleUserId) {

        public static Result changed(long taskId, long previous, long current) {
            return new Result(taskId, Outcome.CHANGED, previous, current);
        }

        public static Result unchanged(long taskId, long current) {
            return new Result(taskId, Outcome.UNCHANGED, current, current);
        }

        public static Result skipped(long taskId, Long current) {
            return new Result(taskId, Outcome.SKIPPED, current, current);
        }

        public boolean changed() {
            return outcome == Outcome.CHANGED;
        }
    }

    enum Outcome {
        CHANGED, UNCHANGED, SKIPPED
    }

    /**
     * 若任务未完成且当前负责人失效，按任务所属部门顺延到该部门有效负责人，
     * 部门无有效负责人时顺延到创始人；否则原样返回。
     *
     * @param taskId         任务标识；归档/不存在返回 SKIPPED
     * @param triggerActorId 触发本次组织修正的真实操作者，用于版本记录
     */
    Result succeedIfInvalid(long taskId, long triggerActorId);
}
