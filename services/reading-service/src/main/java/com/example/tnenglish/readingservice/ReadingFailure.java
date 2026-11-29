package com.example.tnenglish.readingservice;

import java.util.List;
import static com.example.tnenglish.readingservice.ReadingModels.*;

public final class ReadingFailure extends RuntimeException {
    final int status;
    final String code;
    final List<FieldError> fieldErrors;
    public ReadingFailure(int status, String code) { this(status,code,List.of()); }
    public ReadingFailure(int status, String code, List<FieldError> fields) {
        super(code); this.status=status; this.code=code; this.fieldErrors=List.copyOf(fields);
    }
}
