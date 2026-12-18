package com.pandora.server.tests.CommentTest;

import com.pandora.server.requests.CommentView;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.shared.BusinessTime;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/** 评论分页在超大总数与超大偏移下保持显式空页，不把溢出偏移传给仓储。 */
public class CommentPagingOverflowTest {

    private static final UserFact ACTOR = new UserFact(7L, Role.EMPLOYEE);

    private final com.pandora.server.repositories.CommentRepository.CommentRepository comments =
            mock(com.pandora.server.repositories.CommentRepository.CommentRepository.class);
    private final TargetAccess targets = mock(TargetAccess.class);
    private final CommentService service = new CommentService(comments, targets, mock(BusinessTime.class));

    @Test
    void overflowingOffsetWithHugeTotalSkipsQuery() {
        when(comments.count(TargetType.TASK, 1L)).thenReturn(4_000_000_000L);

        PageResult<CommentView> result = service.page(ACTOR, TargetType.TASK, 1L, 30_000_000, 100);

        assertTrue(result.items().isEmpty(), "偏移超出整型范围时不得查询仓储");
        assertTrue(result.last(), "超大总数下仍必须结束分页");
        assertEquals(4_000_000_000L, result.total());
        verify(comments, never()).page(any(TargetType.class), anyLong(), anyInt(), anyInt());
    }
}
