package com.example.tnenglish.vocabularyservice.wordlist.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.wordlist.api.VocabularyWordlistController.SavedWordResponse;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore.DictionaryEntry;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.DictionarySearchResult;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Từ điển nhanh toàn hệ thống: tra gộp Catalog đã xuất bản và Sổ từ cá nhân (nếu đã đăng nhập).
 * Không trả userId ra ngoài; luôn đặt Cache-Control: no-store vì phản hồi có thể kèm sổ từ riêng.
 */
@RestController
@RequestMapping("/vocabulary/dictionary")
public class VocabularyDictionaryController {

    private final WordlistService wordlist;

    public VocabularyDictionaryController(WordlistService wordlist) {
        this.wordlist = wordlist;
    }

    @GetMapping("/search")
    public ResponseEntity<ApiResponse<DictionarySearchResponse>> search(
            @RequestParam(required = false) String q,
            @RequestParam(required = false, defaultValue = "12") Integer limit) {
        DictionarySearchResult result = wordlist.searchDictionary(Learner.fromSecurityContext(), q, limit);
        DictionarySearchResponse body = new DictionarySearchResponse(
                result.query(),
                result.personal().stream().map(SavedWordResponse::of).toList(),
                result.system());
        return ResponseEntity.ok()
                .cacheControl(CacheControl.noStore())
                .body(ApiResponse.success("Tra từ điển thành công", body));
    }

    public record DictionarySearchResponse(
            String query,
            List<SavedWordResponse> personal,
            List<DictionaryEntry> system) {
    }
}
