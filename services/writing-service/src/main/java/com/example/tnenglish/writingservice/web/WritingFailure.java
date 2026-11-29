package com.example.tnenglish.writingservice.web;
public class WritingFailure extends RuntimeException {
 public final int status; public final String code;
 public WritingFailure(int status,String code){super(code);this.status=status;this.code=code;}
}
