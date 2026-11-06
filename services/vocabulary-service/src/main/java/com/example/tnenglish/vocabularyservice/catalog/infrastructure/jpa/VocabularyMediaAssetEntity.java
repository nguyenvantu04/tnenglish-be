package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

@Entity
@Table(name = "vocabulary_media_assets")
public class VocabularyMediaAssetEntity {
    @Id
    @Column(name = "asset_id", length = 80)
    private String assetId;
    @Column(name = "storage_key", nullable = false, length = 300)
    private String storageKey;
    @Column(name = "content_type", nullable = false, length = 120)
    private String contentType;
    @Column(name = "byte_size", nullable = false)
    private long byteSize;
    @Column(name = "checksum_sha256", length = 64)
    private String checksumSha256;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public String getAssetId() { return assetId; }
    public String getStorageKey() { return storageKey; }
    public String getContentType() { return contentType; }
    public long getByteSize() { return byteSize; }
}
