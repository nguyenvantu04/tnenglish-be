package com.example.tnenglish.aicore.llm;

/** Port gọi LLM (Hexagonal / DIP) để các service nghiệp vụ không phụ thuộc vào provider cụ thể. */
public interface LlmPort {
    LlmResponse complete(LlmConfig config, LlmRequest request);
}
