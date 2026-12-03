package com.example.tnenglish.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.PageResponse;
import jakarta.validation.Valid;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.util.Locale;

@RestController
public class TopicController {
    private final TopicService topics;
    public TopicController(TopicService topics) { this.topics = topics; }

    @GetMapping({"/topics", "/admin/topics"})
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<PageResponse<TopicSnapshot.Topic>> list(
            @RequestParam(defaultValue = "") String keyword, @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size, @RequestParam(defaultValue = "false") boolean activeOnly) {
        if (page < 0 || size < 1 || size > 200) throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        String term = keyword.trim().toLowerCase(Locale.ROOT);
        var all = topics.snapshot().topics().stream().filter(t -> !activeOnly || t.active())
                .filter(t -> t.name().toLowerCase(Locale.ROOT).contains(term)
                        || (t.nameEn() != null && t.nameEn().toLowerCase(Locale.ROOT).contains(term))).toList();
        long offset = (long) page * size;
        int start = (int) Math.min(offset, all.size());
        return ApiResponse.success("Chủ đề dùng chung", PageResponse.of(new PageImpl<>(
                all.subList(start, Math.min(start + size, all.size())), PageRequest.of(page, size), all.size())));
    }

    @PostMapping("/admin/topics") @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<TopicSnapshot.Topic> create(@Valid @RequestBody TopicService.Draft draft, Authentication auth) {
        return ApiResponse.success("Đã tạo chủ đề", topics.create(draft, auth.getName()));
    }

    @PutMapping("/admin/topics/{id}") @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<TopicSnapshot.Topic> update(@PathVariable long id, @Valid @RequestBody TopicService.Draft draft,
                                                  Authentication auth) {
        return ApiResponse.success("Đã sửa chủ đề", topics.update(id, draft, auth.getName()));
    }

    @PutMapping("/admin/topics/{id}/status") @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<TopicSnapshot.Topic> status(@PathVariable long id, @Valid @RequestBody TopicService.Status input,
                                                  Authentication auth) {
        return ApiResponse.success("Đã đổi trạng thái chủ đề", topics.status(id, input, auth.getName()));
    }
}
