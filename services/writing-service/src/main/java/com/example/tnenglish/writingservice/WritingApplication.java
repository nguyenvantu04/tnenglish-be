package com.example.tnenglish.writingservice;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;
@SpringBootApplication(scanBasePackages={"com.example.tnenglish.writingservice"})
@EnableScheduling
public class WritingApplication {
 public static void main(String[] args){SpringApplication.run(WritingApplication.class,args);}
}
