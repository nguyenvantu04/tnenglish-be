package com.example.tnenglish.vocabularyservice.wordlist.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordLookupAiService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

/** POST yêu cầu JWT; GET catalog công khai không mở quyền gọi AI. Không tự lưu gợi ý. */
@RestController
@RequestMapping("/vocabulary/me/word-lookup-ai")
public class WordLookupAiController {
    private final WordLookupAiService service;

    public WordLookupAiController(WordLookupAiService service) { this.service = service; }

    @PostMapping
    public ResponseEntity<ApiResponse<WordLookupAiService.Suggestion>> explain(@Valid @RequestBody Request body,
            @RequestHeader(value = "Idempotency-Key", required = false) String requestId) {
        var result = service.explain(Learner.fromSecurityContext(), body.word(), body.context(), body.language(), requestId);
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .body(ApiResponse.success("Gợi ý tra từ AI", result));
    }

    public record Request(@NotBlank @Size(max = 100) String word,
                          @Size(max = 1000) String context,
                          @NotBlank @Pattern(regexp = "vi|en") String language) {}
}
