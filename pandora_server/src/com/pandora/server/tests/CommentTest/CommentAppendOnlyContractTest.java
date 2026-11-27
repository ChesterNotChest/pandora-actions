package com.pandora.server.tests.CommentTest;

import com.pandora.server.controller.CommentController;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.requests.CommentView;
import com.pandora.server.schema.Comment;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.PermissionService;
import jakarta.persistence.Column;
import org.hibernate.annotations.Immutable;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

public class CommentAppendOnlyContractTest {
    @Test void oldDeleteRouteDoesNotExistOrReachBusinessMethods() throws Exception {
        var permissions = mock(PermissionService.class);
        var comments = mock(CommentService.class);
        var http = MockMvcBuilders.standaloneSetup(new CommentController(permissions, comments)).build();
        http.perform(delete("/api/comments/1")).andExpect(status().isNotFound());
        http.perform(delete("/api/comments/1").header("Authorization", "Bearer obsolete-client"))
                .andExpect(status().isNotFound());
        verifyNoInteractions(permissions, comments);
    }

    @Test void controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities() throws Exception {
        for (Class<?> type : List.of(CommentController.class, CommentService.class, CommentRepository.class, Comment.class)) {
            for (Method method : type.getMethods()) {
                String name = method.getName().toLowerCase(java.util.Locale.ROOT);
                assertFalse(name.contains("delete") || name.contains("remove") || name.contains("disable")
                        || name.contains("restore"), type.getSimpleName() + "." + method.getName());
            }
        }
        assertTrue(Comment.class.isAnnotationPresent(Immutable.class));
        var legacy = Comment.class.getDeclaredField("legacyDisabled");
        assertFalse(legacy.getAnnotation(Column.class).updatable());
        assertFalse(Arrays.stream(CommentView.class.getRecordComponents()).anyMatch(c -> c.getName().equals("canDelete")));
    }
}
