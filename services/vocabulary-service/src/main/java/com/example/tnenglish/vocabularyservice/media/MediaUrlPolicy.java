package com.example.tnenglish.vocabularyservice.media;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

import java.util.regex.Pattern;

/** Không fetch URL tùy ý và không nhận path traversal. */
public final class MediaUrlPolicy {
    private static final Pattern ASSET_ID = Pattern.compile("[A-Za-z0-9][A-Za-z0-9._-]{0,79}");

    public void requireSafeAssetId(String assetId) {
        if (assetId == null
                || assetId.contains("..")
                || assetId.contains("/")
                || assetId.contains("\\")
                || assetId.contains(":")
                || assetId.contains("?")
                || !ASSET_ID.matcher(assetId).matches()) {
            throw new AppException(VocabularyErrorCode.MEDIA_PATH_REJECTED);
        }
    }
}
