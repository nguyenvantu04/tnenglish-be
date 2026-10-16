package com.example.tnenglish.service.impl;

import com.alibaba.excel.EasyExcel;
import com.alibaba.excel.read.listener.PageReadListener;
import com.example.tnenglish.dto.request.VocabularyCreateRequest;
import com.example.tnenglish.dto.request.VocabularyUpdateRequest;
import com.example.tnenglish.dto.response.CsvImportResponse;
import com.example.tnenglish.dto.response.ExcelImportResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.VocabularyResponse;
import com.example.tnenglish.entity.Vocabulary;
import com.example.tnenglish.entity.WordSet;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.PartOfSpeech;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.importFile.dto.Excel.ErrorReportDto;
import com.example.tnenglish.importFile.dto.Excel.ExcelValidationResult;
import com.example.tnenglish.importFile.dto.Excel.RowError;
import com.example.tnenglish.importFile.dto.Excel.WordExcelImportDto;
import com.example.tnenglish.mapper.VocabularyMapper;
import com.example.tnenglish.repository.VocabularyRepository;
import com.example.tnenglish.repository.WordSetRepository;
import com.example.tnenglish.service.interfaces.VocabularyService;
import com.example.tnenglish.util.CsvParser;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

import static com.example.tnenglish.config.RedisCacheConfig.CACHE_VOCABULARIES;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
@Slf4j
public class VocabularyImplement implements VocabularyService {

    VocabularyRepository vocabularyRepository;
    WordSetRepository wordSetRepository;
    VocabularyMapper vocabularyMapper;
    VocabularyAccessService vocabularyAccessService;
    VocabularyListCache vocabularyListCache;
    ErrorReportService errorReportService;

    @Override
    @CacheEvict(value = CACHE_VOCABULARIES, allEntries = true)
    public VocabularyResponse create(VocabularyCreateRequest request) {
        WordSet wordSet = findActiveWordSetOrThrow(request.wordSetId());
        ensureVocabularyUniqueInWordSet(request.word(), request.meaning(), request.wordSetId(), null);

        Vocabulary vocabulary = vocabularyMapper.toVocabulary(request);
        vocabulary.setWordSet(wordSet);
        vocabulary = vocabularyRepository.save(vocabulary);
        return vocabularyMapper.toVocabularyResponse(vocabulary);
    }

    @Override
    @Transactional
    @CacheEvict(value = CACHE_VOCABULARIES, allEntries = true)
    public VocabularyResponse update(Long id, VocabularyUpdateRequest request) {
        Vocabulary vocabulary = findActiveOrThrow(id);

        if (request.wordSetId() != null) {
            WordSet wordSet = findActiveWordSetOrThrow(request.wordSetId());
            vocabulary.setWordSet(wordSet);
        }

        Long effectiveWordSetId = request.wordSetId() != null
                ? request.wordSetId()
                : vocabulary.getWordSet().getId();
        String effectiveWord = request.word() != null ? request.word() : vocabulary.getWord();
        String effectiveMeaning = request.meaning() != null ? request.meaning() : vocabulary.getMeaning();
        ensureVocabularyUniqueInWordSet(effectiveWord, effectiveMeaning, effectiveWordSetId, vocabulary.getId());

        vocabularyMapper.updateVocabulary(request, vocabulary);
        return vocabularyMapper.toVocabularyResponse(vocabulary);
    }

    @Override
    @Cacheable(value = CACHE_VOCABULARIES, key = "#id")
    public VocabularyResponse getById(Long id) {
        Vocabulary vocabulary = findActiveOrThrow(id);
        vocabularyAccessService.assertCanAccessVocabulary(vocabulary);
        return vocabularyMapper.toVocabularyResponse(vocabulary);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<VocabularyResponse> list(String keyword, Long wordSetId, Long vocabularySetId,
            Pageable pageable) {

        if (!StringUtils.hasText(keyword)) {
            if (wordSetId != null) {
                vocabularyAccessService.assertCanAccessWordSetId(wordSetId);
            } else if (vocabularySetId != null) {
                vocabularyAccessService.assertCanAccessVocabularySetId(vocabularySetId);
            }
        }

        String normalizedKeyword = StringUtils.hasText(keyword) ? keyword.trim() : null;
        boolean premiumAccess = vocabularyAccessService.currentUserHasPremiumAccess();

        return vocabularyListCache.getList(normalizedKeyword, wordSetId, vocabularySetId, premiumAccess, pageable);
    }

    @Override
    @CacheEvict(value = CACHE_VOCABULARIES, allEntries = true)
    public void delete(Long id) {
        Vocabulary vocabulary = findActiveOrThrow(id);
        vocabulary.setRevokedAt(Instant.now());
        vocabularyRepository.save(vocabulary);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<VocabularyResponse> listForAdmin(String keyword, Long wordSetId, Long vocabularySetId,
            Pageable pageable) {
        Page<Vocabulary> page;

        if (StringUtils.hasText(keyword)) {
            page = vocabularyRepository.searchByKeywordForAdmin(keyword.trim(), pageable);
        } else if (wordSetId != null) {
            page = vocabularyRepository.findByWordSetId(wordSetId, pageable);
        } else if (vocabularySetId != null) {
            page = vocabularyRepository.findByVocabularySetIdForAdmin(vocabularySetId, pageable);
        } else {
            page = vocabularyRepository.findAll(pageable);
        }

        return PageResponse.of(page.map(vocabularyMapper::toVocabularyResponse));
    }

    @Override
    @Transactional(readOnly = true)
    public VocabularyResponse getByIdForAdmin(Long id) {
        Vocabulary vocabulary = vocabularyRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_NOT_FOUND));
        return vocabularyMapper.toVocabularyResponse(vocabulary);
    }

    @Override
    @Transactional
    @CacheEvict(value = CACHE_VOCABULARIES, allEntries = true)
    public VocabularyResponse restore(Long id) {
        Vocabulary vocabulary = vocabularyRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_NOT_FOUND));
        vocabulary.setRevokedAt(null);
        return vocabularyMapper.toVocabularyResponse(vocabularyRepository.save(vocabulary));
    }

    private static final int EXPECTED_COLUMNS = 8;

    @Override
    @Transactional
    @CacheEvict(value = CACHE_VOCABULARIES, allEntries = true)
    public CsvImportResponse importCsv(Long wordSetId, MultipartFile file) {
        WordSet wordSet = findActiveWordSetOrThrow(wordSetId);

        List<Vocabulary> toSave = new ArrayList<>();
        List<String> errors = new ArrayList<>();
        Set<String> importedKeys = new HashSet<>();
        int totalRows = 0;

        try (BufferedReader reader = new BufferedReader(
                new InputStreamReader(file.getInputStream(), StandardCharsets.UTF_8))) {

            String header = reader.readLine();
            if (header == null || header.isBlank()) {
                throw new AppException(ErrorCode.CSV_INVALID_FORMAT);
            }

            List<String> headerCols = CsvParser.parseLine(header);
            if (headerCols.size() < 2
                    || !headerCols.get(0).trim().equalsIgnoreCase("word")
                    || !headerCols.get(1).trim().equalsIgnoreCase("meaning")) {
                throw new AppException(ErrorCode.CSV_INVALID_FORMAT);
            }

            String line;
            int lineNumber = 1;
            while ((line = reader.readLine()) != null) {
                lineNumber++;
                if (line.isBlank())
                    continue;
                totalRows++;

                try {
                    List<String> cols = CsvParser.parseLine(line);
                    if (cols.size() < 2) {
                        errors.add("Dòng " + lineNumber + ": thiếu cột (cần ít nhất word, meaning)");
                        continue;
                    }

                    String word = cols.get(0).trim();
                    String meaning = cols.get(1).trim();
                    if (word.isEmpty() || meaning.isEmpty()) {
                        errors.add("Dòng " + lineNumber + ": word hoặc meaning rỗng");
                        continue;
                    }

                    String duplicateKey = vocabularyDuplicateKey(word, meaning);
                    if (!importedKeys.add(duplicateKey)) {
                        errors.add("Dòng " + lineNumber + ": word và meaning bị trùng trong file");
                        continue;
                    }
                    if (vocabularyExistsInWordSet(word, meaning, wordSetId, null)) {
                        errors.add("Dòng " + lineNumber + ": word và meaning đã tồn tại trong unit");
                        continue;
                    }

                    Vocabulary vocabulary = Vocabulary.builder()
                            .word(word)
                            .meaning(meaning)
                            .pronunciation(safeGet(cols, 2))
                            .exampleSentence(safeGet(cols, 3))
                            .audioUrl(safeGet(cols, 4))
                            .imageUrl(safeGet(cols, 5))
                            .level(parseEnum(Level.class, safeGet(cols, 6)))
                            .partOfSpeech(parseEnum(PartOfSpeech.class, safeGet(cols, 7)))
                            .wordSet(wordSet)
                            .build();
                    toSave.add(vocabulary);

                } catch (Exception e) {
                    errors.add("Dòng " + lineNumber + ": " + e.getMessage());
                }
            }
        } catch (AppException e) {
            throw e;
        } catch (Exception e) {
            log.error("Lỗi đọc file CSV", e);
            throw new AppException(ErrorCode.CSV_INVALID_FORMAT);
        }

        if (!toSave.isEmpty()) {
            vocabularyRepository.saveAll(toSave);
        }

        return new CsvImportResponse(totalRows, toSave.size(), errors.size(), errors);
    }

    @Override
    @Transactional
    @CacheEvict(value = CACHE_VOCABULARIES, allEntries = true)
    public ExcelImportResponse importExcel(Long wordSetId, MultipartFile file) {
        WordSet wordSet = findActiveWordSetOrThrow(wordSetId);
        List<WordExcelImportDto> excelData = readExcelFile(file);
        ExcelValidationResult validation = validateExcelData(excelData, wordSetId);
        int imported = 0;
        if (validation.getValidWords() != null && !validation.getValidWords().isEmpty()) {
            List<Vocabulary> vocabularies = validation.getValidWords().stream()
                    .map(v -> {
                        return mapToVocabulary(v, wordSet);
                    }).toList();
            vocabularyRepository.saveAll(vocabularies);
            imported = vocabularies.size();
        }

        byte[] report = null;
        String errorDownLoadUrl = null;
        if (!validation.getErrors().isEmpty()) {
            report = generateErrorReport(validation.getErrors());
            String reportId = errorReportService.saveErrorReport(wordSetId, report);
            if (reportId != null) {
                errorDownLoadUrl = "/admin/word-sets/" + wordSetId + "/import/errors/" + reportId;
            }
        }
        return new ExcelImportResponse(
                validation.getTotalRows(),
                imported,
                validation.getTotalRows() - imported,
                validation.getErrors(),
                errorDownLoadUrl);
    }

    private Vocabulary findActiveOrThrow(Long id) {
        return vocabularyRepository.findByIdAndRevokedAtIsNull(id)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_NOT_FOUND));
    }

    private WordSet findActiveWordSetOrThrow(Long wordSetId) {
        return wordSetRepository.findByIdAndRevokedAtIsNull(wordSetId)
                .orElseThrow(() -> new AppException(ErrorCode.WORD_SET_NOT_FOUND));
    }

    private void ensureVocabularyUniqueInWordSet(String word, String meaning, Long wordSetId, Long currentId) {
        if (!StringUtils.hasText(word) || !StringUtils.hasText(meaning) || wordSetId == null) {
            return;
        }
        if (vocabularyExistsInWordSet(word, meaning, wordSetId, currentId)) {
            throw new AppException(ErrorCode.VOCABULARY_ALREADY_EXISTS);
        }
    }

    private boolean vocabularyExistsInWordSet(String word, String meaning, Long wordSetId, Long currentId) {
        String normalizedWord = word.trim();
        String normalizedMeaning = meaning.trim();
        if (currentId == null) {
            return vocabularyRepository.existsByWordIgnoreCaseAndMeaningIgnoreCaseAndWordSetIdAndRevokedAtIsNull(
                    normalizedWord, normalizedMeaning, wordSetId);
        }
        return vocabularyRepository.existsByWordIgnoreCaseAndMeaningIgnoreCaseAndWordSetIdAndIdNotAndRevokedAtIsNull(
                normalizedWord, normalizedMeaning, wordSetId, currentId);
    }

    private String vocabularyDuplicateKey(String word, String meaning) {
        return word.trim().toLowerCase(Locale.ROOT) + "||" + meaning.trim().toLowerCase(Locale.ROOT);
    }

    private String safeGet(List<String> cols, int index) {
        if (index >= cols.size())
            return null;
        return CsvParser.emptyToNull(cols.get(index));
    }

    private <E extends Enum<E>> E parseEnum(Class<E> enumClass, String value) {
        if (!StringUtils.hasText(value))
            return null;
        return Enum.valueOf(enumClass, value.trim().toUpperCase(Locale.ROOT));
    }

    private <E extends Enum<E>> boolean isValidEnumValue(Class<E> enumClass, String value) {
        if (!StringUtils.hasText(value)) {
            return true;
        }
        try {
            parseEnum(enumClass, value);
            return true;
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    private List<WordExcelImportDto> readExcelFile(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new AppException(ErrorCode.FILE_EMPTY);
        }
        if (!isExcelFile(file)) {
            throw new AppException(ErrorCode.FILE_TYPE_NOT_ALLOWED);
        }

        List<WordExcelImportDto> wordList = new ArrayList<>();
        try {
            EasyExcel.read(file.getInputStream(), WordExcelImportDto.class,
                    new PageReadListener<WordExcelImportDto>(
                            wordList::addAll))
                    .sheet()
                    .headRowNumber(1)
                    .doRead();
        } catch (Exception e) {
            log.error("Lỗi đọc file Excel", e);
            throw new AppException(ErrorCode.EXCEL_INVALID_FORMAT);
        }
        return wordList;
    }

    private boolean isExcelFile(MultipartFile file) {
        String filename = file.getOriginalFilename();
        if (filename == null || filename.isBlank()) {
            return false;
        }
        String lowercaseFilename = filename.toLowerCase(Locale.ROOT);
        return lowercaseFilename.endsWith(".xlsx") || lowercaseFilename.endsWith(".xls");
    }

    public ExcelValidationResult validateExcelData(List<WordExcelImportDto> excelData, Long wordSetId) {

        ExcelValidationResult result = new ExcelValidationResult();
        result.setTotalRows(excelData.size());
        Set<String> importedKeys = new HashSet<>();

        for (int i = 0; i < excelData.size(); i++) {
            WordExcelImportDto dto = excelData.get(i);
            int rowNumber = i + 2;
            if (dto.getWord() == null || dto.getWord().trim().isEmpty()) {
                result.getErrors().add(new RowError(dto, "Từ (word) không được để trống", rowNumber));
                continue;
            }

            if (dto.getMeaning() == null || dto.getMeaning().trim().isEmpty()) {
                result.getErrors().add(new RowError(dto, "Nghĩa (meaning) không được để trống", rowNumber));
                continue;
            }

            if (!isValidEnumValue(Level.class, dto.getLevel())) {
                result.getErrors().add(new RowError(dto, "Level không hợp lệ", rowNumber));
                continue;
            }
            if (!isValidEnumValue(PartOfSpeech.class, dto.getPartOfSpeech())) {
                result.getErrors().add(new RowError(dto, "Part of speech không hợp lệ", rowNumber));
                continue;
            }

            String word = dto.getWord().trim();
            String meaning = dto.getMeaning().trim();
            String duplicateKey = vocabularyDuplicateKey(word, meaning);
            if (!importedKeys.add(duplicateKey)) {
                result.getErrors().add(new RowError(dto, "Word và meaning bị trùng trong file", rowNumber));
                continue;
            }
            if (vocabularyExistsInWordSet(word, meaning, wordSetId, null)) {
                result.getErrors().add(new RowError(dto, "Word và meaning đã tồn tại trong unit", rowNumber));
                continue;
            }

            result.getValidWords().add(dto);
        }

        return result;
    }

    private Vocabulary mapToVocabulary(WordExcelImportDto dto, WordSet wordSet) {
        Vocabulary vocabulary = new Vocabulary();
        vocabulary.setWord(dto.getWord().trim());
        vocabulary.setMeaning(dto.getMeaning().trim());
        vocabulary.setPronunciation(dto.getPronunciation());
        vocabulary.setExampleSentence(dto.getExampleSentence());
        vocabulary.setAudioUrl(dto.getAudioUrl());
        vocabulary.setImageUrl(dto.getImageUrl());
        vocabulary.setWordSet(wordSet);

        vocabulary.setLevel(parseEnum(Level.class, dto.getLevel()));
        vocabulary.setPartOfSpeech(parseEnum(PartOfSpeech.class, dto.getPartOfSpeech()));

        return vocabulary;
    }

    private byte[] generateErrorReport(List<RowError> rowErrors) {
        if (rowErrors == null || rowErrors.isEmpty()) {
            return new byte[0];
        }
        List<ErrorReportDto> errorReportDtoList = rowErrors.stream()
                .map(failed -> {
                    WordExcelImportDto wordExcelImportDto = failed.wordError();
                    ErrorReportDto reportDto = new ErrorReportDto();
                    reportDto.setWord(wordExcelImportDto.getWord());
                    reportDto.setMeaning(wordExcelImportDto.getMeaning());
                    reportDto.setPronunciation(wordExcelImportDto.getPronunciation());
                    reportDto.setExampleSentence(wordExcelImportDto.getExampleSentence());
                    reportDto.setAudioUrl(wordExcelImportDto.getAudioUrl());
                    reportDto.setImageUrl(wordExcelImportDto.getImageUrl());
                    reportDto.setLevel(wordExcelImportDto.getLevel());
                    reportDto.setPartOfSpeech(wordExcelImportDto.getPartOfSpeech());
                    reportDto.setErrorMessage(failed.message());
                    return reportDto;
                })
                .toList();
        try (ByteArrayOutputStream outputStream = new ByteArrayOutputStream()) {
            EasyExcel.write(outputStream, ErrorReportDto.class)
                    .sheet("Dòng lỗi")
                    .doWrite(errorReportDtoList);

            return outputStream.toByteArray();
        } catch (Exception e) {
            throw new RuntimeException("Không thể tạo file báo lỗi", e);
        }
    }
}
