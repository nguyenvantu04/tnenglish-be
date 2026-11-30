package com.example.tnenglish.common.topics;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

/** Inherited REST contract; concrete controller declares its service-local URL and authorization. */
public abstract class ModuleTopicController {
    private final ModuleTopicStore store;
    protected ModuleTopicController(ModuleTopicStore store) { this.store = store; }
    protected void authorize(Authentication auth) {
        if (auth == null || auth.getAuthorities().stream().noneMatch(a -> "ROLE_ADMIN".equals(a.getAuthority())))
            throw new ResponseStatusException(HttpStatus.FORBIDDEN);
    }
    @GetMapping
    public ApiResponse<ModuleTopicStore.Page> list(Authentication auth,
            @RequestParam(defaultValue="") String keyword, @RequestParam(defaultValue="0") int page,
            @RequestParam(defaultValue="20") int size, @RequestParam(defaultValue="false") boolean activeOnly) {
        authorize(auth);
        return ApiResponse.success("Danh mục của tính năng", store.list(keyword, page, size, activeOnly));
    }
    @PostMapping @ResponseStatus(HttpStatus.CREATED)
    @com.example.tnenglish.common.cache.CatalogChanged
    public ApiResponse<TopicSnapshot.Topic> create(Authentication auth, @RequestBody ModuleTopicStore.Draft draft) {
        authorize(auth);
        return ApiResponse.success("Đã tạo danh mục", store.create(draft, auth.getName()));
    }
    @PutMapping("/{id}")
    @com.example.tnenglish.common.cache.CatalogChanged
    public ApiResponse<TopicSnapshot.Topic> update(Authentication auth, @PathVariable long id, @RequestBody ModuleTopicStore.Draft draft) {
        authorize(auth);
        return ApiResponse.success("Đã sửa danh mục", store.update(id, draft, auth.getName()));
    }
    @PutMapping("/{id}/status")
    @com.example.tnenglish.common.cache.CatalogChanged
    public ApiResponse<TopicSnapshot.Topic> status(Authentication auth, @PathVariable long id, @RequestBody ModuleTopicStore.Status status) {
        authorize(auth);
        return ApiResponse.success("Đã đổi trạng thái danh mục", store.status(id, status, auth.getName()));
    }
}
