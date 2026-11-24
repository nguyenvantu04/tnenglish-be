package com.example.tnenglish.vocabularyservice.catalog.application;

/** Full creation input; metadata-only updates keep their existing replacement contract. */
public record AdminWordSetCreateDraft(int expectedCollectionVersion, String name, String description,
        String cefrLevel, String groupKey, String groupLabel, Integer groupSortOrder) {
    public AdminWordSetCreateDraft validated() {
        AdminWordSetDraft metadata = new AdminWordSetDraft(expectedCollectionVersion, name, description).validated();
        AdminWordSetLevelDraft level = new AdminWordSetLevelDraft(expectedCollectionVersion, cefrLevel).validated();
        AdminWordSetGroupDraft group = new AdminWordSetGroupDraft(expectedCollectionVersion,
                groupKey, groupLabel, groupSortOrder).validated();
        return new AdminWordSetCreateDraft(expectedCollectionVersion, metadata.name(), metadata.description(),
                level.cefrLevel(), group.groupKey(), group.groupLabel(), group.groupSortOrder());
    }
}
